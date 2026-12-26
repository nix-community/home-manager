"""Unit and integration tests for lakefs_sync.

Run unit tests only:
    python3 -B -W error::ResourceWarning -m unittest -v test_lakefs_sync.py

Run unit + real lakeFS integration tests (lakectl only sets up / inspects):
    LAKEFS=... LAKECTL=... RCLONE=... \\
        python3 -B -W error::ResourceWarning -m unittest -v test_lakefs_sync.py
"""

from __future__ import annotations

import contextlib
import fcntl
import http.server
import json
import os
import secrets
import shutil
import socket
import stat
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from unittest import mock
from collections.abc import Callable, Iterator, Sequence
from dataclasses import dataclass
from datetime import datetime
from pathlib import Path
from typing import Any, Literal
from urllib.parse import parse_qs, urlsplit

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import lakefs_sync as ls  # noqa: E402

SCRIPT_PATH = HERE / "lakefs_sync.py"
QUICKSTART_KEY = "AKIAIOSFOLQUICKSTART"
QUICKSTART_SECRET = "wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY"

Handler = Callable[[http.server.BaseHTTPRequestHandler], None]
InterceptResult = tuple[int, Any] | Literal["kill"] | None
Interceptor = Callable[[str, str, bytes], InterceptResult]


def _free_port() -> int:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
        sock.bind(("127.0.0.1", 0))
        return int(sock.getsockname()[1])


def _can_listen() -> bool:
    try:
        _free_port()
    except OSError:  # e.g. the macOS Nix sandbox
        return False
    return True


needs_sockets = unittest.skipUnless(_can_listen(), "local sockets are not allowed")


@contextlib.contextmanager
def _http_server(handle: Handler) -> Iterator[tuple[str, http.server.HTTPServer]]:
    class _Handler(http.server.BaseHTTPRequestHandler):
        def _any(self) -> None:
            handle(self)

        do_GET = do_POST = do_PUT = do_DELETE = do_HEAD = _any

        def log_message(self, *_: object) -> None:
            pass

    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), _Handler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        yield f"http://127.0.0.1:{server.server_address[1]}", server
    finally:
        server.shutdown()
        server.server_close()
        thread.join(timeout=5)


def _reply(
    req: http.server.BaseHTTPRequestHandler, code: int, body: Any = None
) -> None:
    data = b"" if body is None else json.dumps(body).encode()
    req.send_response(code)
    req.send_header("Content-Type", "application/json")
    req.send_header("Content-Length", str(len(data)))
    req.end_headers()
    req.wfile.write(data)


def _healthy(req: http.server.BaseHTTPRequestHandler) -> None:
    _reply(req, 204 if req.path == "/api/v1/healthcheck" else 404)


@contextlib.contextmanager
def _fault_proxy(upstream_port: int, intercept: Interceptor) -> Iterator[str]:
    """Raw TCP proxy in front of lakeFS: peeks HTTP headers to inject 503s or kill the route."""
    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(("127.0.0.1", 0))
    srv.listen(64)
    port, stop, lock = int(srv.getsockname()[1]), threading.Event(), threading.Lock()
    active: set[socket.socket] = set()
    workers: list[threading.Thread] = []

    def kill_all() -> None:
        stop.set()
        with contextlib.suppress(OSError):
            srv.close()
        with lock:
            socks = list(active)
        for s in socks:
            with contextlib.suppress(OSError):
                s.shutdown(socket.SHUT_RDWR)
            with contextlib.suppress(OSError):
                s.close()

    def pipe(src: socket.socket, dst: socket.socket) -> None:
        try:
            while data := src.recv(65536):
                dst.sendall(data)
        except OSError:
            pass
        finally:
            with contextlib.suppress(OSError):
                dst.shutdown(socket.SHUT_WR)

    def handle(client: socket.socket) -> None:
        up: socket.socket | None = None
        with lock:
            active.add(client)
        try:
            buf = b""
            while b"\r\n\r\n" not in buf and (chunk := client.recv(65536)):
                buf += chunk
            if b"\r\n\r\n" not in buf:
                return
            head, rest = buf.split(b"\r\n\r\n", 1)
            lines = head.split(b"\r\n")
            method, path, _ = lines[0].decode("latin1").split(" ", 2)
            body = b""
            if path.startswith("/api/v1/"):
                hdrs = {
                    k.strip().lower(): v.strip()
                    for ln in lines[1:]
                    if b":" in ln
                    for k, v in (ln.decode("latin1").split(":", 1),)
                }
                cl = int(hdrs.get("content-length", "0"))
                while len(rest) < cl and (chunk := client.recv(65536)):
                    rest += chunk
                body = rest[:cl]
            action = intercept(method, path, body)
            if action == "kill":
                kill_all()
                return
            if isinstance(action, tuple):
                payload = json.dumps(action[1]).encode()
                client.sendall(
                    f"HTTP/1.1 {action[0]} Err\r\nContent-Type: application/json\r\nContent-Length: {len(payload)}\r\nConnection: close\r\n\r\n".encode()
                    + payload
                )
                return
            up = socket.create_connection(("127.0.0.1", upstream_port), timeout=10)
            up.settimeout(None)
            with lock:
                active.add(up)
            up.sendall(head + b"\r\n\r\n" + rest)
            fwd = threading.Thread(target=pipe, args=(client, up), daemon=True)
            fwd.start()
            pipe(up, client)
            fwd.join(timeout=2)
        except OSError:
            pass
        finally:
            with lock:
                active.discard(client)
                if up is not None:
                    active.discard(up)
            client.close()
            if up is not None:
                up.close()

    def accept_loop() -> None:
        while not stop.is_set():
            try:
                client, _ = srv.accept()
            except OSError:
                break
            t = threading.Thread(target=handle, args=(client,), daemon=True)
            workers.append(t)
            t.start()

    loop = threading.Thread(target=accept_loop, daemon=True)
    loop.start()
    try:
        yield f"http://127.0.0.1:{port}"
    finally:
        kill_all()
        loop.join(timeout=2)
        for t in workers:
            t.join(timeout=2)


def _config(**overrides: Any) -> dict[str, Any]:
    return {
        "host": "my.laptop",
        "repository": "files",
        "branch": "main",
        "state": "/tmp/state",
        "credentialsFile": "/run/secrets/lakefs.json",
        "rclone": "/bin/rclone",
        "routes": [{"name": "lan", "endpoint": "http://lakefs.lan:8000/"}],
        "folders": [
            {
                "name": "Shared/data/",
                "path": "/tmp/shared",
                "mode": "push",
                "maxDelete": 50,
                "filters": "/tmp/f",
            }
        ],
    } | overrides


# ------------------------------------------------------------------ unit ---


class TestPure(unittest.TestCase):
    def test_conflict_name(self) -> None:
        now = datetime(2026, 12, 3, 9, 5, 7)
        cases = {
            (
                "Documents/one.txt",
                "a",
            ): "Documents/one (conflict from a 2026-12-03 090507).txt",
            ("notes", "b"): "notes (conflict from b 2026-12-03 090507)",
            (
                "x/archive.tar.gz",
                "c",
            ): "x/archive.tar (conflict from c 2026-12-03 090507).gz",
            ("y/.env", "a/b\x00"): "y/.env (conflict from a-b 2026-12-03 090507)",
            (
                "y/.env.local",
                "host",
            ): "y/.env (conflict from host 2026-12-03 090507).local",
        }
        for (path, who), want in cases.items():
            with self.subTest(path=path):
                self.assertEqual(ls.conflict_name(path, who, now=now), want)

    def test_summary_and_commit_message(self) -> None:
        changes = [
            ls.Change(ls.ChangeKind.ADDED, "D/a"),
            ls.Change(ls.ChangeKind.ADDED, "D/b"),
            ls.Change(ls.ChangeKind.REMOVED, "D/c"),
            ls.Change(ls.ChangeKind.CONFLICT, "D/d"),
        ]
        self.assertEqual(
            (ls.summarize(changes), ls.summarize([])),
            ("2 added, 1 removed", "no changes"),
        )
        self.assertEqual(
            ls.commit_message("D", "a", changes[:2]),
            "D from a: 2 added\n\n  added D/a\n  added D/b",
        )
        lines = ls.commit_message(
            "D", "a", [ls.Change(ls.ChangeKind.CHANGED, f"D/{i}") for i in range(51)]
        ).splitlines()
        self.assertEqual(
            (lines[0], len(lines), lines[-1]), ("D from a: 51 changed", 53, "  …")
        )

    def test_config_parsing_and_validation(self) -> None:
        cfg = ls.Config.from_dict(_config())
        (folder,) = cfg.folders
        self.assertEqual(
            (cfg.sync_branch, cfg.routes[0], folder.name, folder.mode),
            (
                "sync-my-laptop",
                ls.Route("lan", "http://lakefs.lan:8000"),
                "Shared/data",
                ls.SyncMode.PUSH,
            ),
        )
        self.assertTrue(folder.owns(ls.Change(ls.ChangeKind.ADDED, "Shared/data/x")))
        self.assertFalse(folder.owns(ls.Change(ls.ChangeKind.ADDED, "Shared/data2/x")))
        self.assertEqual(cfg.select_folders(["Shared/data", "Shared/data"]), (folder,))
        with self.assertRaises(ls.SyncError) as ctx:
            cfg.select_folders(["missing"])
        self.assertEqual(ctx.exception.exit_code, ls.Exit.USAGE)

        self.assertEqual((cfg.max_duration, cfg.trash_days), (None, 0))
        limited = ls.Config.from_dict(
            _config(
                maxDuration=1200,
                trashDays=30,
                folders=[_config()["folders"][0] | {"mode": "copy"}],
            )
        )
        self.assertEqual(
            (limited.max_duration, limited.trash_days, limited.folders[0].mode),
            (1200, 30, ls.SyncMode.COPY),
        )

        f = _config()["folders"][0]
        bad = {
            "no routes": _config(routes=[]),
            "missing endpoint": _config(routes=[{"name": "x"}]),
            "duplicate folders": _config(folders=[f, f]),
            "maxDelete > 100": _config(folders=[f | {"maxDelete": 101}]),
            "maxDelete < 0": _config(folders=[f | {"maxDelete": -1}]),
            "bad mode": _config(folders=[f | {"mode": "pull"}]),
            "maxDuration 0": _config(maxDuration=0),
            "trashDays < 0": _config(trashDays=-1),
            "missing rclone": {k: v for k, v in _config().items() if k != "rclone"},
        }
        for label, data in bad.items():
            with self.subTest(label), self.assertRaises(ls.SyncError) as ctx:
                ls.Config.from_dict(data)
            self.assertEqual(ctx.exception.exit_code, ls.Exit.USAGE)

    def test_credentials_and_lock(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            p = root / "creds.json"
            p.write_text('{"access_key_id": "AK", "secret_access_key": "SK"}')
            creds = ls.Credentials.from_file(p)
            self.assertEqual(creds.auth_header, "Basic QUs6U0s=")
            self.assertNotIn("SK", repr(creds))
            for text in (
                '{"access_key_id": "AK"}',
                '{"access_key_id": "", "secret_access_key": "SK"}',
                "nope",
            ):
                p.write_text(text)
                with self.subTest(text), self.assertRaises(ls.SyncError) as ctx:
                    ls.Credentials.from_file(p)
                self.assertEqual(ctx.exception.exit_code, ls.Exit.FAILURE)

            lock_path = root / "state" / "run.lock"
            with ls.run_lock(lock_path) as first:
                self.assertTrue(first)
                self.assertEqual(stat.S_IMODE(lock_path.parent.stat().st_mode), 0o700)
                with ls.run_lock(lock_path) as second:
                    self.assertFalse(second)
            with ls.run_lock(lock_path) as again:
                self.assertTrue(again)


@needs_sockets
class TestNetwork(unittest.TestCase):
    def test_diff_pagination_and_prefix_skip(self) -> None:
        pages = {
            "": {
                "results": [
                    {"type": "added", "path": "D/a b.txt", "path_type": "object"},
                    {
                        "type": "prefix_changed",
                        "path": "D/x/",
                        "path_type": "common_prefix",
                    },
                ],
                "pagination": {"has_more": True, "next_offset": "D/a b.txt"},
            },
            "D/a b.txt": {
                "results": [
                    {"type": "conflict", "path": "D/c.txt", "path_type": "object"},
                    {"type": "removed", "path": "D/d.txt", "path_type": "object"},
                ],
                "pagination": {"has_more": False},
            },
        }
        seen: list[str] = []

        def handle(req: http.server.BaseHTTPRequestHandler) -> None:
            url = urlsplit(req.path)
            seen.append(url.path)
            self.assertEqual(req.headers["Authorization"], "Basic YTpi")
            _reply(req, 200, pages[parse_qs(url.query).get("after", [""])[0]])

        with _http_server(handle) as (ep, _):
            got = ls.LakeFS(ep, "files", ls.Credentials("a", "b")).diff(
                "main", "sync-a/b"
            )
        self.assertEqual(
            got,
            (
                ls.Change(ls.ChangeKind.ADDED, "D/a b.txt"),
                ls.Change(ls.ChangeKind.CONFLICT, "D/c.txt"),
                ls.Change(ls.ChangeKind.REMOVED, "D/d.txt"),
            ),
        )
        self.assertEqual(
            set(seen), {"/api/v1/repositories/files/refs/main/diff/sync-a%2Fb"}
        )

    def test_retry_reads_not_writes_and_404_semantics(self) -> None:
        calls: list[str] = []

        def handle(req: http.server.BaseHTTPRequestHandler) -> None:
            calls.append(req.command)
            if req.command == "GET" and len(calls) <= 2:
                _reply(req, 429 if len(calls) == 1 else 503, {"message": "busy"})
            elif req.command == "POST":
                _reply(req, 503, {"message": "write busy"})
            elif req.path.endswith("/nope"):
                _reply(req, 404, {"message": "not found"})
            else:
                _reply(req, 200, {"id": "main"})

        with _http_server(handle) as (ep, _):
            api = ls.LakeFS(ep, "files", ls.Credentials("a", "b"), backoff=(0, 0))
            self.assertTrue(api.branch_exists("main"))
            self.assertEqual(calls, ["GET", "GET", "GET"])
            with self.assertRaises(ls.ApiError) as ctx:
                api.commit("main", "m", {})
            self.assertEqual((ctx.exception.status, calls.count("POST")), (503, 1))
            self.assertFalse(api.branch_exists("nope"))

        dead = ls.LakeFS(
            f"http://127.0.0.1:{_free_port()}",
            "files",
            ls.Credentials("a", "b"),
            backoff=(),
        )
        with self.assertRaises(ls.SyncError) as ctx2:
            dead.branch_exists("main")
        self.assertEqual(ctx2.exception.exit_code, ls.Exit.UNREACHABLE)

    def test_route_failover_order(self) -> None:
        with _http_server(_healthy) as (ep1, srv1), _http_server(_healthy) as (ep2, _):
            cfg = ls.Config.from_dict(
                _config(
                    routes=[
                        {
                            "name": "down",
                            "endpoint": f"http://127.0.0.1:{_free_port()}",
                        },
                        {"name": "one", "endpoint": ep1},
                        {"name": "two", "endpoint": ep2},
                    ]
                )
            )
            session = ls.SyncSession(cfg, ls.Credentials("a", "b"))
            self.assertEqual(session.connect(), ep1)
            session.ensure_reachable()
            self.assertEqual(session.api.endpoint, ep1)
            srv1.shutdown()
            srv1.server_close()
            session.ensure_reachable()
            self.assertEqual(session.api.endpoint, ep2)
        with self.assertRaises(ls.SyncError) as ctx:
            session.ensure_reachable()
        self.assertEqual(ctx.exception.exit_code, ls.Exit.UNREACHABLE)


# ----------------------------------------------------------- integration ---


class _LakefsServer:
    def __init__(self, lakefs_bin: str, lakectl_bin: str, rclone_bin: str) -> None:
        self.lakefs_bin, self.lakectl_bin, self.rclone_bin = (
            lakefs_bin,
            lakectl_bin,
            rclone_bin,
        )
        self._tmpdir = tempfile.TemporaryDirectory(prefix="lakefs-sync-test-")
        self.root = Path(self._tmpdir.name)
        self.port = _free_port()
        self.endpoint = f"http://127.0.0.1:{self.port}"
        self.creds_file = self.root / "creds.json"
        self.creds_file.write_text(
            json.dumps(
                {
                    "access_key_id": QUICKSTART_KEY,
                    "secret_access_key": QUICKSTART_SECRET,
                }
            ),
            encoding="utf-8",
        )
        self._proc: subprocess.Popen[str] | None = None
        self._log_file: Any = None

    def start(self) -> None:
        env = os.environ | {
            "HOME": str(self.root / "home"),
            "LAKEFS_LISTEN_ADDRESS": f"127.0.0.1:{self.port}",
            "LAKEFS_STATS_ENABLED": "false",
            "LAKEFS_SECURITY_CHECK_LATEST_VERSION": "false",
            "LAKEFS_BLOCKSTORE_LOCAL_PATH": str(self.root / "blockstore"),
            "LAKEFS_DATABASE_LOCAL_PATH": str(self.root / "database"),
            "LAKEFS_COMMITTED_LOCAL_CACHE_DIR": str(self.root / "cache"),
        }
        (self.root / "home").mkdir(parents=True, exist_ok=True)
        log_path = self.root / "lakefs.log"
        self._log_file = log_path.open("w", encoding="utf-8")
        self._proc = subprocess.Popen(
            [self.lakefs_bin, "run", "--quickstart"],
            env=env,
            stdin=subprocess.DEVNULL,
            stdout=self._log_file,
            stderr=subprocess.STDOUT,
            text=True,
        )
        deadline = time.monotonic() + 30.0
        while time.monotonic() < deadline:
            if ls.check_health(self.endpoint, timeout=1.0):
                return
            if self._proc.poll() is not None:
                self.stop()
                raise RuntimeError(
                    f"lakefs exited early:\n{log_path.read_text(encoding='utf-8')}"
                )
            time.sleep(0.2)
        self.stop()
        raise RuntimeError(
            f"lakefs failed to start:\n{log_path.read_text(encoding='utf-8')}"
        )

    def stop(self) -> None:
        if self._proc is not None and self._proc.poll() is None:
            self._proc.terminate()
            try:
                self._proc.wait(timeout=10)
            except subprocess.TimeoutExpired:
                self._proc.kill()
                self._proc.wait()
        if self._log_file is not None and not self._log_file.closed:
            self._log_file.close()
        self._tmpdir.cleanup()

    def lakectl(
        self, *args: str, check: bool = True
    ) -> subprocess.CompletedProcess[str]:
        env = os.environ | {
            "LAKECTL_SERVER_ENDPOINT_URL": self.endpoint,
            "LAKECTL_CREDENTIALS_ACCESS_KEY_ID": QUICKSTART_KEY,
            "LAKECTL_CREDENTIALS_SECRET_ACCESS_KEY": QUICKSTART_SECRET,
        }
        return subprocess.run(
            (self.lakectl_bin, *args),
            env=env,
            capture_output=True,
            text=True,
            check=check,
        )

    def create_repo(self) -> str:
        name = f"test-{secrets.token_hex(4)}"
        self.lakectl("repo", "create", f"lakefs://{name}", f"local://{name}")
        return name


_LAKEFS_BIN, _LAKECTL_BIN, _RCLONE_BIN = (
    os.environ.get(k) for k in ("LAKEFS", "LAKECTL", "RCLONE")
)
_INTEGRATION_READY = bool(_LAKEFS_BIN and _LAKECTL_BIN and _RCLONE_BIN)
_SERVER: _LakefsServer | None = None


def setUpModule() -> None:
    global _SERVER
    if _INTEGRATION_READY:
        assert _LAKEFS_BIN and _LAKECTL_BIN and _RCLONE_BIN
        _SERVER = _LakefsServer(_LAKEFS_BIN, _LAKECTL_BIN, _RCLONE_BIN)
        _SERVER.start()


def tearDownModule() -> None:
    global _SERVER
    if _SERVER is not None:
        _SERVER.stop()
        _SERVER = None


@dataclass
class Machine:
    """Simulated client machine with folders, state dir, config, and sync helpers."""

    host: str
    root: Path
    state: Path
    config: Path
    folders: dict[str, Path]
    case: unittest.TestCase

    def path(self, rel: str = "", folder: str = "Documents") -> Path:
        return self.folders[folder] / rel if rel else self.folders[folder]

    def put(
        self,
        rel: str,
        content: str,
        folder: str = "Documents",
        *,
        mtime: float | None = None,
    ) -> Path:
        target = self.path(rel, folder)
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(content, encoding="utf-8")
        if mtime is not None:
            os.utime(target, (mtime, mtime))
        return target

    def read(self, rel: str, folder: str = "Documents") -> str | None:
        target = self.path(rel, folder)
        return target.read_text(encoding="utf-8") if target.exists() else None

    def rm(self, rel: str, folder: str = "Documents") -> None:
        target = self.path(rel, folder)
        if target.is_dir():
            shutil.rmtree(target)
        elif target.exists():
            target.unlink()

    def glob(self, pattern: str, folder: str = "Documents") -> list[Path]:
        return sorted(self.path(folder=folder).glob(pattern))

    def workdir(self, folder: str = "Documents") -> Path:
        return self.state / "bisync" / folder.replace("/", "_")

    def set_routes(self, routes: list[dict[str, str]]) -> None:
        data = json.loads(self.config.read_text(encoding="utf-8")) | {"routes": routes}
        self.config.write_text(json.dumps(data), encoding="utf-8")

    def sync(
        self, *folders: str, expect: int = ls.Exit.OK
    ) -> subprocess.CompletedProcess[str]:
        res = subprocess.run(
            [sys.executable, str(SCRIPT_PATH), "--config", str(self.config), *folders],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            check=False,
        )
        self.case.assertEqual(
            res.returncode,
            expect,
            f"{self.host} exited {res.returncode} (want {expect}):\n{res.stdout}{res.stderr}",
        )
        return res


@needs_sockets
@unittest.skipUnless(
    _INTEGRATION_READY, "set LAKEFS, LAKECTL, and RCLONE to run integration tests"
)
class TestIntegration(unittest.TestCase):
    """Independent end-to-end scenarios against a real quickstart lakeFS server."""

    def setUp(self) -> None:
        assert _SERVER is not None
        self.server = _SERVER
        self.repo = self.server.create_repo()
        tmp = tempfile.TemporaryDirectory(prefix="lakefs-sync-case-")
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.empty_filters = self._filters("empty")

    def _filters(self, name: str, *patterns: str) -> Path:
        path = self.root / f"{name}.filters"
        path.write_text(
            "".join(f"- {p}\n- {p}/**\n" for p in patterns), encoding="utf-8"
        )
        return path

    def make_machine(
        self,
        host: str,
        *,
        folders: Sequence[tuple[str, str, int, Path]] | None = None,
        routes: list[dict[str, str]] | None = None,
        creds_file: Path | None = None,
        **extra: Any,
    ) -> Machine:
        base, state = self.root / host, self.root / host / "state"
        spec = (
            folders
            if folders is not None
            else [("Documents", "both", 50, self.empty_filters)]
        )
        folder_map, folder_cfg = {}, []
        for name, mode, max_delete, flt in spec:
            local = base / name.replace("/", "_")
            local.mkdir(parents=True, exist_ok=True)
            folder_map[name] = local
            folder_cfg.append(
                {
                    "name": name,
                    "path": str(local),
                    "mode": mode,
                    "maxDelete": max_delete,
                    "filters": str(flt),
                }
            )
        cfg_path = base / "config.json"
        cfg_path.write_text(
            json.dumps(
                _config(
                    host=host,
                    repository=self.repo,
                    branch="main",
                    state=str(state),
                    credentialsFile=str(creds_file or self.server.creds_file),
                    rclone=self.server.rclone_bin,
                    routes=routes
                    or [{"name": "local", "endpoint": self.server.endpoint}],
                    folders=folder_cfg,
                    **extra,
                )
            ),
            encoding="utf-8",
        )
        return Machine(host, base, state, cfg_path, folder_map, self)

    def upload(self, branch: str, path: str, content: str) -> None:
        tmp = self.root / f"up-{secrets.token_hex(4)}"
        tmp.write_text(content, encoding="utf-8")
        self.server.lakectl(
            "fs", "upload", "-s", str(tmp), f"lakefs://{self.repo}/{branch}/{path}"
        )

    def commit_branch(self, branch: str, message: str) -> None:
        self.server.lakectl("commit", f"lakefs://{self.repo}/{branch}", "-m", message)

    def ls(self, prefix: str = "", branch: str = "main") -> str:
        return self.server.lakectl(
            "fs", "ls", "-r", f"lakefs://{self.repo}/{branch}/{prefix}", check=False
        ).stdout

    def cat(self, path: str, branch: str = "main") -> str:
        return self.server.lakectl(
            "fs", "cat", f"lakefs://{self.repo}/{branch}/{path}"
        ).stdout

    def history(self, branch: str = "main") -> str:
        return self.server.lakectl(
            "log", "--amount", "100", f"lakefs://{self.repo}/{branch}", check=False
        ).stdout

    def assert_idempotent(self, *machines: Machine) -> None:
        before = sum(
            1 for ln in self.history("main").splitlines() if ln.startswith("ID:")
        )
        for m in machines:
            m.sync()
        after = sum(
            1 for ln in self.history("main").splitlines() if ln.startswith("ID:")
        )
        self.assertEqual(after, before, "idle runs added commits to main")

    # -- scenarios --

    def test_excludes_push_history_and_folder_subset(self) -> None:
        docs_f = self._filters("docs", "node_modules", "*.log", "/build")
        a = self.make_machine(
            "a",
            folders=[
                ("Documents", "both", 50, docs_f),
                ("App-a", "push", 50, self.empty_filters),
                ("Shared/data", "both", 50, self.empty_filters),
            ],
            routes=[
                {"name": "down", "endpoint": f"http://127.0.0.1:{_free_port()}"},
                {"name": "local", "endpoint": self.server.endpoint},
            ],
        )
        b = self.make_machine(
            "b",
            folders=[
                ("Documents", "both", 50, docs_f),
                ("App-b", "push", 50, self.empty_filters),
                ("Shared/data", "both", 50, self.empty_filters),
            ],
        )
        for rel, body in (
            ("one.txt", "one"),
            ("sub/two words.txt", "two"),
            ("node_modules/dep/i.js", "dep"),
            ("app/node_modules/x.js", "nested"),
            ("debug.log", "noise"),
            ("build/out.bin", "top"),
            ("src/build/kept.txt", "kept"),
        ):
            a.put(rel, body)
        a.put("state.json", "app state", folder="App-a")
        a.sync()

        docs_ls = self.ls("Documents/")
        self.assertIn("sub/two words.txt", docs_ls)
        self.assertIn("src/build/kept.txt", docs_ls)
        for excluded in ("node_modules", "debug.log", " Documents/build/"):
            self.assertNotIn(excluded, docs_ls)
        self.assertIn("state.json", self.ls("App-a/"))

        hist_a = self.history("sync-a")
        self.assertIn("Documents from a: 3 added", hist_a)
        self.assertRegex(hist_a, r"folder *= Documents")
        self.assertRegex(hist_a, r"added *= 3")
        self.assertIn("a: App-a, Documents", self.history("main"))

        # Excluded file uploaded by a peer without excludes is neither downloaded nor deleted.
        self.upload("main", "Documents/vendor.log", "vendor")
        self.commit_branch("main", "peer without excludes")
        a.put("after.txt", "a again")
        a.sync()
        self.assertIsNone(a.read("vendor.log"))
        self.assertIn("vendor.log", self.ls("Documents/"))

        b.put("node_modules/dep/i.js", "b-dep")
        b.sync()
        self.assertEqual(
            (b.read("sub/two words.txt"), b.read("node_modules/dep/i.js")),
            ("two", "b-dep"),
        )
        self.assertIsNone(b.read("state.json", folder="App-b"))

        # Folder subset by name (including a slash) syncs only the named folder.
        b.put("only.txt", "only", folder="Shared/data")
        b.put("not-now.txt", "later", folder="Documents")
        b.sync("Shared/data")
        self.assertIn("only.txt", self.ls("Shared/data/"))
        self.assertNotIn("not-now.txt", self.ls("Documents/"))
        a.sync("Shared/data")
        self.assertEqual(a.read("only.txt", folder="Shared/data"), "only")
        self.assert_idempotent(a)

    def test_join_and_three_machines_editing_same_file(self) -> None:
        a, b, c = (self.make_machine(h) for h in ("a", "b", "c"))
        a.put("shared.txt", "v0")
        a.put("only-a.txt", "from a")
        a.sync()

        # b joins with its own differing shared.txt: keeps its own and saves server's beside it.
        b.put("shared.txt", "b-join")
        b.sync()
        self.assertEqual(
            (b.read("only-a.txt"), b.read("shared.txt")), ("from a", "b-join")
        )
        self.assertTrue(
            any(
                p.read_text() == "v0"
                for p in b.glob("shared (conflict from the server*")
            )
        )

        a.sync()
        c.sync()
        base_t = time.time() + 10
        a.put("shared.txt", "edit-a", mtime=base_t)
        b.put("shared.txt", "edit-b", mtime=base_t + 5)
        c.put("shared.txt", "edit-c-newest", mtime=base_t + 10)
        for m in (a, b, c, a, b, c):
            m.sync()

        for m in (a, b, c):
            self.assertEqual(m.read("shared.txt"), "edit-c-newest")
            versions = {p.read_text() for p in m.glob("shared*")}
            self.assertTrue(
                {"edit-a", "edit-b", "edit-c-newest"}.issubset(versions),
                (m.host, versions),
            )
        self.assertEqual(self.cat("Documents/shared.txt"), "edit-c-newest")
        self.assert_idempotent(a, b, c)

    def test_both_machines_cut_off_after_commit_before_merge(self) -> None:
        a, b = self.make_machine("a"), self.make_machine("b")
        a.put("clash.txt", "base")
        a.sync()
        b.sync()

        def kill_on_merge(method: str, path: str, _body: bytes) -> InterceptResult:
            return "kill" if method == "POST" and "/merge/" in path else None

        t = time.time() + 10
        for m, val, extra, dt in (
            (a, "a-version", "only-a.txt", 0),
            (b, "b-version", "only-b.txt", 5),
        ):
            m.put("clash.txt", val, mtime=t + dt)
            m.put(extra, f"from {m.host}")
            with _fault_proxy(self.server.port, kill_on_merge) as ep:
                m.set_routes([{"name": "flaky", "endpoint": ep}])
                m.sync(expect=ls.Exit.UNREACHABLE)
            m.set_routes([{"name": "local", "endpoint": self.server.endpoint}])

        self.assertEqual(self.cat("Documents/clash.txt"), "base")
        a.sync()
        b.sync()
        a.sync()

        self.assertEqual(self.cat("Documents/clash.txt"), "a-version")
        self.assertIn("a: Documents", self.history("main"))
        self.assertIn("clash (conflict from b", self.ls("Documents/"))
        self.assertRegex(self.history("sync-b"), r"kind *= conflict")
        for m in (a, b):
            self.assertEqual(
                (m.read("clash.txt"), m.read("only-a.txt"), m.read("only-b.txt")),
                ("a-version", "from a", "from b"),
            )
            self.assertTrue(
                any(
                    p.read_text() == "b-version"
                    for p in m.glob("clash (conflict from b*")
                )
            )
        self.assert_idempotent(a, b)

    def test_delete_races_edit_at_bisync_and_merge_layers(self) -> None:
        a, b = self.make_machine("a"), self.make_machine("b")
        for name in (
            "plain.txt",
            "bisync_del_a.txt",
            "bisync_del_b.txt",
            "merge_del_b.txt",
            "merge_del_a.txt",
        ):
            a.put(name, "init")
        a.sync()
        b.sync()

        # Bisync layer: uncontested delete propagates; delete vs edit preserves the edit both ways.
        t = time.time() + 10
        a.rm("plain.txt")
        a.rm("bisync_del_a.txt")
        a.put("bisync_del_b.txt", "a-edited", mtime=t)
        a.sync()
        self.assertIn("removed", self.history("main"))

        b.put("bisync_del_a.txt", "b-edited", mtime=t + 5)
        b.rm("bisync_del_b.txt")
        b.sync()
        a.sync()
        self.assertIsNone(b.read("plain.txt"))
        self.assertEqual(
            (a.read("bisync_del_a.txt"), b.read("bisync_del_a.txt")),
            ("b-edited", "b-edited"),
        )
        self.assertEqual(
            (a.read("bisync_del_b.txt"), b.read("bisync_del_b.txt")),
            ("a-edited", "a-edited"),
        )

        # Merge layer: unmerged delete vs edit on sync-b vs main preserves the edit both ways.
        self.server.lakectl(
            "fs", "rm", f"lakefs://{self.repo}/sync-b/Documents/merge_del_b.txt"
        )
        b.rm("merge_del_b.txt")
        self.upload("sync-b", "Documents/merge_del_a.txt", "b-kept-edit")
        b.put("merge_del_a.txt", "b-kept-edit", mtime=t + 10)
        self.commit_branch("sync-b", "b unmerged delete + edit")

        a.put("merge_del_b.txt", "a-kept-edit", mtime=t + 10)
        a.rm("merge_del_a.txt")
        a.sync()
        b.sync()
        a.sync()
        self.assertEqual(
            (self.cat("Documents/merge_del_b.txt"), b.read("merge_del_b.txt")),
            ("a-kept-edit", "a-kept-edit"),
        )
        self.assertTrue(
            any(
                p.read_text() == "b-kept-edit"
                for p in b.glob("merge_del_a (conflict from b*")
            )
        )
        self.assert_idempotent(a, b)

    def test_interrupted_uploads_stray_recovery_and_corrupt_bisync_state(self) -> None:
        a = self.make_machine("a")
        a.put("base.txt", "v1")
        a.sync()

        # 1. Uncommitted upload in a folder is finished and pulled; 2. Stray upload gets kind=recovery.
        self.upload("sync-a", "Documents/half.txt", "halfway")
        self.assertIn("finishing an interrupted run", a.sync().stderr)
        self.assertEqual(
            (self.cat("Documents/half.txt"), a.read("half.txt")), ("halfway", "halfway")
        )

        self.upload("sync-a", "Elsewhere/stray.txt", "left behind")
        self.assertIn("recovered uncommitted changes: 1 added", a.sync().stderr)
        self.assertEqual(self.cat("Elsewhere/stray.txt"), "left behind")
        self.assertRegex(self.history("sync-a"), r"kind *= recovery")

        # 3. Corrupt bisync workdir (0-byte .lck, comment-only .path1.lst, missing .path2.lst, stale .lst-new).
        wd = a.workdir("Documents")
        (wd / "stale.lck").write_bytes(b"")
        for p2 in wd.glob("*.path2.lst"):
            p2.unlink()
        for p1 in wd.glob("*.path1.lst"):
            p1.write_text("# header only\n", encoding="utf-8")
        (wd / "junk.path1.lst-new").write_text("partial", encoding="utf-8")

        self.upload("main", "Documents/base.txt", "server-v2")
        self.commit_branch("main", "remote edit while bisync broken")
        a.put("base.txt", "local-v2")
        a.put("new-local.txt", "fresh")

        a.sync()
        self.assertFalse((wd / "stale.lck").exists())
        self.assertEqual(
            (a.read("base.txt"), self.cat("Documents/new-local.txt")),
            ("local-v2", "fresh"),
        )
        self.assertTrue(
            any(
                p.read_text() == "server-v2"
                for p in a.glob("base (conflict from the server*")
            )
        )
        self.assert_idempotent(a)

    def test_mass_delete_guards_both_push_and_all_files_changed(self) -> None:
        a = self.make_machine(
            "a",
            folders=[
                ("Documents", "both", 50, self.empty_filters),
                ("Small", "both", 50, self.empty_filters),
                ("Push", "push", 50, self.empty_filters),
            ],
        )
        for i in range(10):
            a.put(f"f{i}.txt", str(i), folder="Documents")
        a.put("only.txt", "v1", folder="Small")
        for i in range(60):
            a.put(f"p{i}.txt", str(i), folder="Push")
        a.sync()

        # 1-file folder: edit triggers "all files were changed" (no deletes -> recovers); delete is refused.
        a.put("only.txt", "v2", folder="Small", mtime=time.time() + 10)
        a.sync("Small")
        self.assertEqual(self.cat("Small/only.txt"), "v2")
        a.rm("only.txt", folder="Small")
        a.sync("Small", expect=ls.Exit.FAILURE)
        self.assertIn("only.txt", self.ls("Small/"))
        a.put("only.txt", "v2", folder="Small")

        # Mass delete in Documents (>50%) and Push (>50 floor) both abort, while Small still syncs.
        for i in range(6):
            a.rm(f"f{i}.txt", folder="Documents")
        for i in range(60):
            a.rm(f"p{i}.txt", folder="Push")
        a.put("extra.txt", "still syncs", folder="Small")
        a.sync(expect=ls.Exit.FAILURE)
        self.assertIn("f0.txt", self.ls("Documents/"))
        self.assertIn("p0.txt", self.ls("Push/"))
        self.assertEqual(self.cat("Small/extra.txt"), "still syncs")

    def test_cli_lock_and_unreachable_guards(self) -> None:
        a = self.make_machine("a")
        self.assertIn(
            "no folder named NoSuchFolder",
            a.sync("NoSuchFolder", expect=ls.Exit.USAGE).stderr,
        )
        bad_creds = self.make_machine("badcreds", creds_file=self.root / "missing.json")
        self.assertIn(
            "no lakeFS access key", bad_creds.sync(expect=ls.Exit.FAILURE).stderr
        )

        a.put("blocked.txt", "wait")
        a.state.mkdir(parents=True, exist_ok=True)
        with (a.state / "run.lock").open("a", encoding="utf-8") as handle:
            fcntl.flock(handle.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
            try:
                res_lock = a.sync(expect=ls.Exit.OK)
            finally:
                fcntl.flock(handle.fileno(), fcntl.LOCK_UN)
        self.assertIn("another lakefs-sync run is in progress", res_lock.stderr)
        self.assertNotIn("blocked.txt", self.ls("Documents/"))

        offline = self.make_machine(
            "offline",
            routes=[{"name": "dead", "endpoint": f"http://127.0.0.1:{_free_port()}"}],
        )
        offline.put("waiting.txt", "later")
        offline.sync(expect=ls.Exit.UNREACHABLE)

    def test_transient_503_retries_reads_and_write_503_isolates_folder(self) -> None:
        diff_gets = alpha_commits = 0

        def intercept(method: str, path: str, body: bytes) -> InterceptResult:
            nonlocal diff_gets, alpha_commits
            if method == "GET" and "/diff" in path:
                diff_gets += 1
                if diff_gets == 1:
                    return (503, {"message": "transient read error"})
            if method == "POST" and path.endswith("/commits") and b"Alpha from" in body:
                alpha_commits += 1
                return (503, {"message": "commit rejected"})
            return None

        with _fault_proxy(self.server.port, intercept) as proxy_ep:
            a = self.make_machine(
                "a",
                folders=[
                    ("Alpha", "both", 50, self.empty_filters),
                    ("Beta", "both", 50, self.empty_filters),
                ],
                routes=[{"name": "proxy", "endpoint": proxy_ep}],
            )
            a.put("b1.txt", "ok", folder="Beta")
            a.sync("Beta")
            self.assertGreaterEqual(diff_gets, 2)
            self.assertEqual(self.cat("Beta/b1.txt"), "ok")

            a.put("a1.txt", "fails-commit", folder="Alpha")
            a.put("b2.txt", "succeeds", folder="Beta")
            a.sync(expect=ls.Exit.FAILURE)
            self.assertEqual(alpha_commits, 1)
            self.assertEqual(self.cat("Beta/b2.txt"), "succeeds")

    def test_mid_run_route_failover_and_abort_without_half_merge(self) -> None:
        def kill_on_merge(method: str, path: str, _body: bytes) -> InterceptResult:
            return "kill" if method == "POST" and "/merge/" in path else None

        with _fault_proxy(self.server.port, kill_on_merge) as proxy_ep:
            solo = self.make_machine(
                "solo", routes=[{"name": "only", "endpoint": proxy_ep}]
            )
            solo.put("unmerged.txt", "held back")
            solo.sync(expect=ls.Exit.UNREACHABLE)
        self.assertNotIn("unmerged.txt", self.ls("Documents/", branch="main"))
        self.assertIn("unmerged.txt", self.ls("Documents/", branch="sync-solo"))

        with _fault_proxy(self.server.port, kill_on_merge) as proxy_ep:
            a = self.make_machine(
                "a",
                routes=[
                    {"name": "flaky", "endpoint": proxy_ep},
                    {"name": "backup", "endpoint": self.server.endpoint},
                ],
            )
            a.put("via-backup.txt", "made it")
            self.assertIn("reaching lakeFS by backup", a.sync().stderr)
        self.assertEqual(self.cat("Documents/via-backup.txt"), "made it")
        a.set_routes([{"name": "direct", "endpoint": self.server.endpoint}])
        self.assert_idempotent(a)

    def test_copy_mode_keeps_what_it_stored(self) -> None:
        a = self.make_machine(
            "a", folders=[("Archive", "copy", 50, self.empty_filters)]
        )
        for i in range(5):
            a.put(f"old/{i}.txt", f"old {i}", folder="Archive")
        a.sync()
        self.assertIn("old/4.txt", self.ls("Archive/"))

        # Removing local copies, all of them, deletes nothing stored.
        a.rm("old", folder="Archive")
        a.put("new.txt", "new", folder="Archive")
        a.put("old/0.txt", "edited", folder="Archive")
        a.sync()
        listing = self.ls("Archive/")
        self.assertIn("old/4.txt", listing)
        self.assertIn("new.txt", listing)
        self.assertEqual(self.cat("Archive/old/0.txt"), "edited")
        # Nothing stored is brought back either.
        self.assertIsNone(a.read("old/4.txt", folder="Archive"))
        self.assert_idempotent(a)

    def test_time_limit_stops_cleanly_and_resumes(self) -> None:
        folders = [
            ("Documents", "both", 50, self.empty_filters),
            ("Push", "push", 50, self.empty_filters),
            ("Archive", "copy", 50, self.empty_filters),
        ]
        a = self.make_machine("a", folders=folders, maxDuration=2)
        # Requests at a fixed pace, so the limit cuts runs short on any
        # machine, however fast.
        self.enterContext(mock.patch.dict(os.environ, {"RCLONE_TPSLIMIT": "400"}))
        counts = {"Documents": 600, "Push": 300, "Archive": 300}
        for name, n in counts.items():
            for i in range(n):
                a.put(f"d{i % 10}/f{i}.txt", f"{name} {i}", folder=name)

        def until(done: Callable[[], bool], machine: Machine = a) -> tuple[str, int]:
            logs, runs = "", 0
            while runs < 30 and not done():
                runs += 1
                logs += machine.sync().stderr
            self.assertTrue(done(), f"not done after {runs} runs:\n{logs[-2000:]}")
            return logs, runs

        logs, runs = until(
            lambda: all(
                self.ls(f"{name}/").count(".txt") == n for name, n in counts.items()
            )
        )
        self.assertIn("time limit reached", logs, "the limit never cut a run short")
        self.assertGreater(runs, 1)
        for name, n in counts.items():
            # Nothing local changed: no conflict copies, nothing removed.
            self.assertEqual(len(list(a.path(folder=name).rglob("*.txt"))), n, name)
        self.assertEqual(self.cat("Documents/d7/f597.txt"), "Documents 597")

        # A large change after the first sync: bisync is asked to stop at the
        # limit, keeps its listings, and later runs finish without joining
        # again.
        for i in range(600, 1200):
            a.put(f"d{i % 10}/f{i}.txt", f"Documents {i}")
        logs, _ = until(lambda: self.ls("Documents/").count(".txt") == 1200)
        self.assertIn("the rest syncs next run", logs, "bisync was never stopped")
        self.assertNotIn("joined", logs)
        self.assertEqual(len(list(a.path().rglob("*.txt"))), 1200)

        # A peer's edit arrives within a few limited runs.
        b = self.make_machine("b", folders=[folders[0]])
        b.sync()
        b.put("d0/f0.txt", "from b")
        b.sync()
        until(lambda: a.read("d0/f0.txt") == "from b")
        self.assert_idempotent(a, b)

    def test_idle_runs_ask_nothing_per_file_and_checksums_catch_edits(self) -> None:
        a = self.make_machine(
            "a",
            folders=[
                ("Documents", "both", 50, self.empty_filters),
                ("Push", "push", 50, self.empty_filters),
            ],
        )
        b = self.make_machine("b")
        for i in range(300):
            a.put(f"f{i}.txt", f"file {i:03}")
            a.put(f"f{i}.txt", f"file {i:03}", folder="Push")
        a.sync()
        b.sync()

        # rclone logs each request it makes; an idle run makes a handful,
        # not one per file.
        with mock.patch.dict(os.environ, {"RCLONE_DUMP": "headers"}):
            out = a.sync().stderr
        self.assertLess(out.count("HEAD /"), 10, "a request per file on an idle run")

        # An edit that keeps the size and carries an old modification time
        # is still seen, as checksums are compared, both ways.
        a.put("f1.txt", "FILE 001", mtime=time.time() - 400 * 86400)
        a.put("f1.txt", "FILE 001", folder="Push", mtime=time.time() - 400 * 86400)
        a.sync()
        self.assertEqual(self.cat("Documents/f1.txt"), "FILE 001")
        self.assertEqual(self.cat("Push/f1.txt"), "FILE 001")
        b.put("f2.txt", "FILE 002", mtime=time.time() - 400 * 86400)
        b.sync()
        a.sync()
        self.assertEqual(a.read("f2.txt"), "FILE 002")
        self.assert_idempotent(a, b)

    def test_trash_keeps_what_another_machine_deleted_or_replaced(self) -> None:
        a = self.make_machine("a", trashDays=30)
        b = self.make_machine("b", trashDays=30)
        a.put("gone.txt", "precious")
        a.put("edited.txt", "a's first version")
        a.put("kept.txt", "unchanged")
        a.sync()
        b.sync()
        b.rm("gone.txt")
        b.put("edited.txt", "b's version", mtime=time.time() + 10)
        b.sync()
        a.sync()
        self.assertIsNone(a.read("gone.txt"))
        self.assertEqual(a.read("edited.txt"), "b's version")
        today = a.state / "trash" / "Documents" / datetime.now().date().isoformat()
        self.assertEqual((today / "gone.txt").read_text(encoding="utf-8"), "precious")
        self.assertEqual(
            (today / "edited.txt").read_text(encoding="utf-8"), "a's first version"
        )
        # Trash older than the limit is emptied; today's stays.
        stale = a.state / "trash" / "Documents" / "2000-01-01"
        stale.mkdir()
        (stale / "x.txt").write_text("x", encoding="utf-8")
        a.sync()
        self.assertFalse(stale.exists())
        self.assertTrue((today / "gone.txt").exists())
        # The trash is never synced.
        self.assertNotIn("gone.txt", self.ls("Documents/"))

    def test_route_failover_immediately_after_connect(self) -> None:
        saw_health = False

        def die_after_connect(method: str, path: str, _body: bytes) -> InterceptResult:
            nonlocal saw_health
            if path == "/api/v1/healthcheck" and not saw_health:
                saw_health = True
                return None
            return "kill"

        with _fault_proxy(self.server.port, die_after_connect) as proxy_ep:
            a = self.make_machine(
                "a",
                routes=[
                    {"name": "flaky", "endpoint": proxy_ep},
                    {"name": "backup", "endpoint": self.server.endpoint},
                ],
            )
            a.put("after-connect.txt", "survived")
            a.sync()
        self.assertEqual(self.cat("Documents/after-connect.txt"), "survived")


if __name__ == "__main__":
    unittest.main()
