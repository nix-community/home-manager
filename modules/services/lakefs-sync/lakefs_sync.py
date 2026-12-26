"""lakefs-sync: keep local folders in step with a lakeFS branch.

Usage: lakefs-sync --config FILE [-v | --verbose] [FOLDER...]

Speaks to the lakeFS HTTP API v1 with ``urllib.request`` for branching,
paginated diffs, commits, server-side conflict copies and merges, and leaves
data transfers to ``rclone`` (``bisync`` / ``sync``) over lakeFS's S3 gateway.

Phases per run (always writing ``sync-<host>``, never the shared branch):
1. Recover uncommitted changes left on ``sync-<host>`` by an interrupted run.
2. Catch up from the shared branch (atomic hard reset if nothing local is
   unmerged; otherwise merge).
3. Transfer and commit each selected folder (one commit per folder). With a
   time limit, transfers stop cleanly when it is reached and the rest
   continues on the next run.
4. Merge ``sync-<host>`` into the shared branch, preserving local conflict
   copies server-side on HTTP 409.

Exit status: 0 synced (or another run holds the lock), 1 failure, 2 usage,
75 no route to the server answered (the next run tries again), 130 interrupted.
"""

from __future__ import annotations

import argparse
import base64
import contextlib
import errno
import fcntl
import json
import logging
import os
import re
import shutil
import signal
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from collections import Counter
from collections.abc import Callable, Iterator, Mapping, Sequence
from dataclasses import dataclass, field
from datetime import date, datetime, timedelta
from enum import IntEnum, StrEnum
from pathlib import Path, PurePosixPath
from typing import Any, Final, Self

_HOST_UNSAFE_RE: Final = re.compile(r"[^A-Za-z0-9_-]")
_LOOPBACK: Final = frozenset({"127.0.0.1", "localhost", "::1"})
_NO_PROXY: Final = urllib.request.build_opener(urllib.request.ProxyHandler({}))
_TRANSIENT: Final = frozenset({429, 502, 503, 504})
log = logging.getLogger("lakefs-sync")


class Exit(IntEnum):
    OK, FAILURE, USAGE, UNREACHABLE, INTERRUPTED = 0, 1, 2, 75, 130


class SyncMode(StrEnum):
    BOTH, PUSH, COPY = "both", "push", "copy"


class ChangeKind(StrEnum):
    ADDED, CHANGED, REMOVED, CONFLICT = "added", "changed", "removed", "conflict"


class SyncError(Exception):
    def __init__(self, message: str, *, code: Exit = Exit.FAILURE) -> None:
        self.exit_code = code
        super().__init__(message)


class ApiError(SyncError):
    def __init__(self, status: int, message: str) -> None:
        self.status = status
        super().__init__(f"lakeFS API HTTP {status}: {message}")


class CommandError(SyncError):
    def __init__(self, cmd: Sequence[str], code: int, stdout: str, stderr: str) -> None:
        self.command, self.returncode = tuple(cmd), code
        self.stdout, self.stderr = stdout, stderr
        super().__init__(f"{self.command[0]} exited with status {code}")

    @property
    def output(self) -> str:
        return f"{self.stdout}{self.stderr}"


@dataclass(frozen=True, slots=True)
class Change:
    kind: ChangeKind
    path: str


@dataclass(frozen=True, slots=True)
class Route:
    name: str
    endpoint: str

    @classmethod
    def from_dict(cls, data: Mapping[str, Any]) -> Self:
        return cls(str(data["name"]), str(data["endpoint"]).rstrip("/"))


@dataclass(frozen=True, slots=True)
class Folder:
    name: str
    path: Path
    mode: SyncMode
    max_delete: int
    filters: Path

    def workdir(self, state: Path) -> Path:
        return state / "bisync" / self.name.replace("/", "_")

    def trash(self, state: Path) -> Path:
        return state / "trash" / self.name.replace("/", "_")

    def owns(self, change: Change) -> bool:
        return change.path.startswith(f"{self.name}/")


@dataclass(frozen=True, slots=True)
class Config:
    host: str
    repository: str
    branch: str
    state: Path
    credentials_file: Path
    rclone: str
    routes: tuple[Route, ...]
    folders: tuple[Folder, ...]
    # Seconds a run may spend transferring; None for no limit.
    max_duration: int | None = None
    # Days local files that bisync deleted or replaced are kept; 0 for none.
    trash_days: int = 0

    @property
    def sync_branch(self) -> str:
        return f"sync-{_HOST_UNSAFE_RE.sub('-', self.host)}"

    def select_folders(self, names: Sequence[str]) -> tuple[Folder, ...]:
        if not names:
            return self.folders
        by_name = {f.name: f for f in self.folders}
        try:
            return tuple(by_name[n] for n in dict.fromkeys(names))
        except KeyError as exc:
            raise SyncError(f"no folder named {exc.args[0]}", code=Exit.USAGE) from None

    @classmethod
    def from_dict(cls, data: Mapping[str, Any]) -> Self:
        try:
            routes = tuple(map(Route.from_dict, data["routes"]))
            if not routes:
                raise ValueError("at least one route is required")
            folders = tuple(
                Folder(
                    str(f["name"]).strip("/"),
                    Path(f["path"]),
                    SyncMode(f["mode"]),
                    int(f["maxDelete"]),
                    Path(f["filters"]),
                )
                for f in data["folders"]
            )
            if len({f.name for f in folders}) != len(folders):
                raise ValueError("duplicate folder names")
            if any(not (0 <= f.max_delete <= 100) for f in folders):
                raise ValueError("maxDelete must be in 0..100")
            max_duration = data.get("maxDuration")
            if max_duration is not None and int(max_duration) <= 0:
                raise ValueError("maxDuration must be positive")
            trash_days = int(data.get("trashDays", 0))
            if trash_days < 0:
                raise ValueError("trashDays must not be negative")
            return cls(
                str(data["host"]),
                str(data["repository"]),
                str(data["branch"]),
                Path(data["state"]),
                Path(data["credentialsFile"]),
                str(data["rclone"]),
                routes,
                folders,
                None if max_duration is None else int(max_duration),
                trash_days,
            )
        except (KeyError, TypeError, ValueError) as exc:
            raise SyncError(f"invalid config: {exc}", code=Exit.USAGE) from exc

    @classmethod
    def from_file(cls, path: Path) -> Self:
        try:
            return cls.from_dict(json.loads(path.read_text(encoding="utf-8")))
        except (OSError, json.JSONDecodeError) as exc:
            raise SyncError(
                f"could not read config {path}: {exc}", code=Exit.USAGE
            ) from exc


@dataclass(frozen=True, slots=True)
class Credentials:
    access_key_id: str
    secret_access_key: str = field(repr=False)

    @property
    def auth_header(self) -> str:
        raw = f"{self.access_key_id}:{self.secret_access_key}".encode()
        return f"Basic {base64.b64encode(raw).decode('ascii')}"

    @classmethod
    def from_file(cls, path: Path) -> Self:
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
            key, secret = data["access_key_id"], data["secret_access_key"]
            if not (
                isinstance(key, str) and key and isinstance(secret, str) and secret
            ):
                raise ValueError("empty credentials")
            return cls(key, secret)
        except (OSError, json.JSONDecodeError, KeyError, TypeError, ValueError) as exc:
            raise SyncError(f"no lakeFS access key in {path}") from exc


# ------------------------------------------------------------- pure helpers --


def summarize(changes: Sequence[Change]) -> str:
    counts = Counter(c.kind for c in changes)
    kinds = (ChangeKind.ADDED, ChangeKind.CHANGED, ChangeKind.REMOVED)
    return ", ".join(f"{counts[k]} {k}" for k in kinds if counts[k]) or "no changes"


def commit_message(
    folder: str, host: str, changes: Sequence[Change], limit: int = 50
) -> str:
    lines = [f"  {c.kind} {c.path}" for c in changes[:limit]]
    if len(changes) > limit:
        lines.append("  …")
    return f"{folder} from {host}: {summarize(changes)}\n\n" + "\n".join(lines)


def conflict_name(path: str, who: str, *, now: datetime | None = None) -> str:
    safe_who = who.replace("/", "-").replace("\x00", "")
    stamp = (now or datetime.now()).strftime("%Y-%m-%d %H%M%S")
    p = PurePosixPath(path)
    return str(p.with_name(f"{p.stem} (conflict from {safe_who} {stamp}){p.suffix}"))


def _open_url(req: urllib.request.Request | str, timeout: float) -> Any:
    url = req.full_url if isinstance(req, urllib.request.Request) else req
    host = (urllib.parse.urlsplit(url).hostname or "").lower()
    opener = _NO_PROXY.open if host in _LOOPBACK else urllib.request.urlopen
    return opener(req, timeout=timeout)


def check_health(endpoint: str, timeout: float = 10.0) -> bool:
    try:
        with _open_url(f"{endpoint.rstrip('/')}/api/v1/healthcheck", timeout) as resp:
            return 200 <= int(resp.status) < 300
    except (urllib.error.URLError, OSError, TimeoutError, ValueError):
        return False


@contextlib.contextmanager
def run_lock(path: Path) -> Iterator[bool]:
    path.parent.mkdir(parents=True, exist_ok=True)
    os.chmod(path.parent, 0o700)
    with path.open("a", encoding="utf-8") as handle:
        try:
            fcntl.flock(handle.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError as exc:
            if exc.errno in (errno.EACCES, errno.EAGAIN):
                yield False
                return
            raise
        try:
            yield True
        finally:
            fcntl.flock(handle.fileno(), fcntl.LOCK_UN)


# ----------------------------------------------------------- lakeFS REST API -


def _q(segment: str) -> str:
    return urllib.parse.quote(segment, safe="")


class LakeFS:
    """Minimal stdlib HTTP client for lakeFS REST API v1.

    Reads are retried through transient failures (network errors, 429, 502-504);
    writes are not, so a commit or merge is never sent twice.
    """

    def __init__(
        self,
        endpoint: str,
        repo: str,
        creds: Credentials,
        timeout: float = 30.0,
        backoff: Sequence[float] = (1.0, 3.0),
    ) -> None:
        self.endpoint = endpoint.rstrip("/")
        self._base = f"{self.endpoint}/api/v1/repositories/{_q(repo)}"
        self._auth, self._timeout, self._backoff = creds.auth_header, timeout, backoff

    def _req(
        self,
        method: str,
        path: str,
        *,
        params: Mapping[str, str | int] | None = None,
        body: Mapping[str, Any] | None = None,
    ) -> Any:
        url = f"{self._base}{path}" + (
            f"?{urllib.parse.urlencode(params)}" if params else ""
        )
        data = None if body is None else json.dumps(body).encode()
        headers = {"Authorization": self._auth, "Accept": "application/json"}
        if data is not None:
            headers["Content-Type"] = "application/json"
        delays = iter(self._backoff if method == "GET" else ())
        while True:
            log.debug("api %s %s", method, url)
            try:
                request = urllib.request.Request(url, data, headers, method=method)
                with _open_url(request, self._timeout) as r:
                    raw = r.read()
                    if r.headers.get_content_type() == "application/json" and raw:
                        return json.loads(raw)
                    return (
                        raw.decode("utf-8", errors="replace") or None
                    )  # e.g. a commit ID
            except urllib.error.HTTPError as exc:
                with exc:
                    msg = exc.read().decode("utf-8", errors="replace").strip()
                with contextlib.suppress(
                    json.JSONDecodeError, TypeError, AttributeError
                ):
                    msg = json.loads(msg).get("message", msg)
                error: SyncError = ApiError(exc.code, msg or str(exc.reason))
                retry = exc.code in _TRANSIENT
            except (urllib.error.URLError, OSError, TimeoutError) as exc:
                error = SyncError(
                    f"lakeFS request failed: {exc}", code=Exit.UNREACHABLE
                )
                retry = True
            if not retry or (delay := next(delays, None)) is None:
                raise error
            log.debug("retrying in %ss: %s", delay, error)
            time.sleep(delay)

    def branch_exists(self, branch: str) -> bool:
        try:
            self._req("GET", f"/branches/{_q(branch)}")
            return True
        except ApiError as exc:
            if exc.status == 404:
                return False
            raise

    def branch_create(self, name: str, source: str) -> None:
        self._req("POST", "/branches", body={"name": name, "source": source})

    def branch_reset(self, branch: str, ref: str) -> None:
        """Atomically point ``branch`` at ``ref``; refused while it has uncommitted changes."""
        self._req("PUT", f"/branches/{_q(branch)}/hard_reset", params={"ref": ref})

    def diff(self, left: str, right: str | None = None) -> tuple[Change, ...]:
        """Uncommitted changes on ``left``, or what ``right`` has that ``left`` lacks."""
        path = (
            f"/branches/{_q(left)}/diff"
            if right is None
            else f"/refs/{_q(left)}/diff/{_q(right)}"
        )
        out: list[Change] = []
        after = ""
        while True:
            page = self._req("GET", path, params={"amount": 1000, "after": after}) or {}
            out.extend(
                Change(ChangeKind(i["type"]), i["path"])
                for i in page.get("results", ())
                if i.get("type") in ChangeKind
                and i.get("path_type", "object") == "object"
            )
            if not (pag := page.get("pagination") or {}).get("has_more"):
                return tuple(out)
            after = pag["next_offset"]

    def commit(self, branch: str, message: str, meta: Mapping[str, object]) -> None:
        body = {"message": message, "metadata": {k: str(v) for k, v in meta.items()}}
        self._req("POST", f"/branches/{_q(branch)}/commits", body=body)

    def merge(
        self,
        src: str,
        dst: str,
        message: str,
        meta: Mapping[str, object],
        strategy: str | None = None,
    ) -> None:
        body = {"message": message, "metadata": {k: str(v) for k, v in meta.items()}}
        if strategy:
            body["strategy"] = strategy
        self._req("POST", f"/refs/{_q(src)}/merge/{_q(dst)}", body=body)

    def copy_object(self, branch: str, src: str, dest: str) -> bool:
        try:
            self._req(
                "POST",
                f"/branches/{_q(branch)}/objects/copy",
                params={"dest_path": dest},
                body={"src_path": src},
            )
            return True
        except ApiError as exc:
            if exc.status == 404:
                return False
            raise


# --------------------------------------------------------------- sync engine -


class SyncSession:
    def __init__(self, config: Config, creds: Credentials) -> None:
        self.config, self.creds, self.mine = config, creds, config.sync_branch
        self._api: LakeFS | None = None
        self.deadline = (
            None
            if config.max_duration is None
            else time.monotonic() + config.max_duration
        )

    def time_left(self) -> float | None:
        """Seconds left of the run's time limit, if it has one."""
        if self.deadline is None:
            return None
        return max(0.0, self.deadline - time.monotonic())

    def transfer_time(self) -> float | None:
        """Seconds the next transfer may take.

        At least a quarter of the limit, so that listing and checking before
        it can never use up a run's time and leave nothing for transfers:
        every run makes progress.
        """
        left = self.time_left()
        if left is None or self.config.max_duration is None:
            return left
        return max(left, self.config.max_duration / 4)

    @property
    def api(self) -> LakeFS:
        if self._api is None:
            raise SyncError("not connected to lakeFS", code=Exit.UNREACHABLE)
        return self._api

    def connect(self) -> str:
        """Use the first route whose server answers its health check."""
        self._api = None
        for route in self.config.routes:
            if check_health(route.endpoint):
                self._api = LakeFS(route.endpoint, self.config.repository, self.creds)
                if len(self.config.routes) > 1:
                    log.info("reaching lakeFS by %s", route.name)
                return route.endpoint
            log.info("route %s did not answer", route.name)
        raise SyncError(
            "no route to the lakeFS server answered; trying again next run",
            code=Exit.UNREACHABLE,
        )

    def failing_over[T](self, step: Callable[[], T]) -> T:
        """Run ``step``; if the server dropped out under it, rerun it once on another route.

        Every step passed here starts from the server's state, so rerunning is safe.
        """
        try:
            return step()
        except SyncError as exc:
            if exc.exit_code is not Exit.UNREACHABLE:
                raise
            self.ensure_reachable()
            return step()

    def ensure_reachable(self) -> None:
        """After a failure: keep the route if it still answers, else fail over."""
        if self._api is not None and check_health(self._api.endpoint):
            return
        try:
            self.connect()
        except SyncError as exc:
            raise SyncError(
                "the server went out of reach; trying again next run",
                code=Exit.UNREACHABLE,
            ) from exc

    def _rclone_env(self) -> dict[str, str]:
        return os.environ | {
            "LC_ALL": "C.UTF-8",
            "RCLONE_CONFIG_LAKEFS_TYPE": "s3",
            "RCLONE_CONFIG_LAKEFS_PROVIDER": "Other",
            "RCLONE_CONFIG_LAKEFS_ENV_AUTH": "false",
            "RCLONE_CONFIG_LAKEFS_ENDPOINT": self.api.endpoint,
            "RCLONE_CONFIG_LAKEFS_FORCE_PATH_STYLE": "true",
            "RCLONE_CONFIG_LAKEFS_NO_CHECK_BUCKET": "true",
            "RCLONE_CONFIG_LAKEFS_ACCESS_KEY_ID": self.creds.access_key_id,
            "RCLONE_CONFIG_LAKEFS_SECRET_ACCESS_KEY": self.creds.secret_access_key,
            # Local files are compared by checksum, which the listing of the
            # other side carries, so no run asks the server about each file.
            # rclone's hasher keeps the checksums by size and modification
            # time: a file is read again only when it changes.
            "RCLONE_CONFIG_HASHED_TYPE": "hasher",
            "RCLONE_CONFIG_HASHED_REMOTE": "/",
            "RCLONE_CONFIG_HASHED_HASHES": "md5",
            "RCLONE_CONFIG_HASHED_MAX_AGE": "off",
            "RCLONE_CACHE_DIR": str(self.config.state / "rclone-cache"),
        }

    def rclone(
        self, *args: str, check: bool = True
    ) -> subprocess.CompletedProcess[str]:
        cmd = (self.config.rclone, *args)
        log.debug("exec: %s", " ".join(cmd))
        try:
            res = subprocess.run(
                cmd,
                env=self._rclone_env(),
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
            )
        except OSError as exc:
            raise SyncError(f"failed to execute {cmd[0]}: {exc}") from exc
        if check and res.returncode != 0:
            raise CommandError(cmd, res.returncode, res.stdout, res.stderr)
        return res

    def bisync_until_deadline(
        self, *args: str
    ) -> tuple[subprocess.CompletedProcess[str], bool]:
        """Run bisync; once the run's time is up, ask it to stop, as Ctrl-C does.

        bisync answers SIGINT by finishing the transfers under way and saving
        its listings, so the next run carries on where this one stopped. It
        is asked only once it is applying changes and has had a quarter of
        the limit for them: comparing the two sides is never cut short, so
        every run makes progress, however large the folder. Returns the
        result and whether bisync was stopped.
        """
        cmd = (self.config.rclone, "bisync", *args, "-v")
        log.debug("exec: %s", " ".join(cmd))
        try:
            proc = subprocess.Popen(
                cmd,
                env=self._rclone_env(),
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                text=True,
                encoding="utf-8",
                errors="replace",
            )
        except OSError as exc:
            raise SyncError(f"failed to execute {cmd[0]}: {exc}") from exc
        out: list[str] = []
        err: list[str] = []
        applying = threading.Event()

        def drain(stream: Any, into: list[str], watch: bool) -> None:
            for line in stream:
                into.append(line)
                if watch and "Applying changes" in line:
                    applying.set()

        readers = [
            threading.Thread(target=drain, args=(proc.stdout, out, False), daemon=True),
            threading.Thread(target=drain, args=(proc.stderr, err, True), daemon=True),
        ]
        for reader in readers:
            reader.start()
        stopped = False
        applying_since: float | None = None
        least = (self.config.max_duration or 0) / 4
        try:
            while proc.poll() is None:
                if applying.is_set() and applying_since is None:
                    applying_since = time.monotonic()
                if (
                    not stopped
                    and self.time_left() == 0.0
                    and applying_since is not None
                    and time.monotonic() - applying_since >= least
                ):
                    stopped = True
                    proc.send_signal(signal.SIGINT)
                    try:
                        # A graceful shutdown waits for transfers under way.
                        proc.wait(timeout=600)
                    except subprocess.TimeoutExpired:
                        proc.kill()
                    break
                time.sleep(0.2)
            proc.wait()
        except BaseException:
            proc.kill()
            proc.wait()
            raise
        for reader in readers:
            reader.join()
        return (
            subprocess.CompletedProcess(
                cmd, proc.returncode, "".join(out), "".join(err)
            ),
            stopped,
        )

    def prune_trash(self) -> None:
        """Forget trash older than the configured number of days."""
        root = self.config.state / "trash"
        if not root.is_dir():
            return
        oldest = date.today() - timedelta(days=self.config.trash_days)
        for day in root.glob("*/*"):
            try:
                kept = date.fromisoformat(day.name)
            except ValueError:
                continue
            if kept < oldest:
                shutil.rmtree(day, ignore_errors=True)
                log.info("emptied trash from %s", day.name)

    @staticmethod
    def local(path: Path) -> str:
        """A local path through the checksum cache."""
        return "hashed:" + str(path.resolve()).lstrip("/")

    def s3(self, suffix: str) -> str:
        base = f"lakefs:{self.config.repository}/{self.mine}"
        return f"{base}/{suffix.strip('/')}" if suffix.strip("/") else base

    def _recover_uncommitted(self, committed: list[str]) -> None:
        if not (pending := self.api.diff(self.mine)):
            return
        log.info("finishing an interrupted run")
        for folder in self.config.folders:
            if any(map(folder.owns, pending)):
                self.transfer(folder)
                self.commit(folder, committed)
        if stray := self.api.diff(self.mine):
            meta = {"host": self.config.host, "kind": "recovery"}
            self.api.commit(
                self.mine, commit_message("(recovery)", self.config.host, stray), meta
            )
            log.info("recovered uncommitted changes: %s", summarize(stray))

    def catch_up(self) -> None:
        main = self.config.branch
        if not self.api.diff(self.mine, main):
            return
        if not self.api.diff(main, self.mine):
            self.api.branch_reset(self.mine, main)
            return
        self.merge_in(main, self.mine, f"{main} into {self.mine}")

    def merge_in(self, source: str, target: str, message: str) -> None:
        meta = {"host": self.config.host}
        try:
            self.api.merge(source, target, message, meta)
            return
        except ApiError as exc:
            if exc.status != 409:
                raise
        main = self.config.branch
        for change in self.api.diff(main, self.mine):
            if change.kind is ChangeKind.CONFLICT:
                copy = conflict_name(change.path, self.config.host)
                if self.api.copy_object(self.mine, change.path, copy):
                    log.info(
                        "conflict: kept %s's %s as %s",
                        self.config.host,
                        change.path,
                        copy,
                    )
        if self.api.diff(self.mine):
            message_ = f"{self.config.host}: kept its versions of files changed on another machine too"
            self.api.commit(self.mine, message_, meta | {"kind": "conflict"})
        self.api.merge(
            main, self.mine, f"{main} into {self.mine}", meta, strategy="source-wins"
        )
        if target != self.mine:
            self.api.merge(source, target, message, meta)

    def transfer(self, folder: Folder) -> None:
        target, wd = self.s3(folder.name), folder.workdir(self.config.state)
        filters = str(folder.filters)
        folder.path.mkdir(parents=True, exist_ok=True)
        wd.mkdir(parents=True, exist_ok=True)
        retries = ("--retries", "5", "--low-level-retries", "20")
        if folder.mode in (SyncMode.PUSH, SyncMode.COPY):
            if folder.mode is SyncMode.PUSH:
                size = self.rclone(
                    "size", "--json", target, "--filter-from", filters, check=False
                )
                count = 0
                if size.returncode == 0:
                    with contextlib.suppress(
                        json.JSONDecodeError, TypeError, ValueError
                    ):
                        count = int(json.loads(size.stdout).get("count", 0))
                limit = max(50, count * folder.max_delete // 100)
                how = ("sync", "--max-delete", str(limit))
            else:
                # Only adds and updates: a file removed here stays stored.
                how = ("copy",)
            limit_args: tuple[str, ...] = ()
            if (left := self.transfer_time()) is not None:
                limit_args = (
                    "--max-duration",
                    f"{max(round(left), 1)}s",
                    "--cutoff-mode",
                    "soft",
                )
            res = self.rclone(
                how[0], self.local(folder.path), target, "--filter-from", filters,
                "--checksum", *how[1:], *retries, *limit_args,
                "--stats-log-level", "NOTICE", "--stats", "0", check=False,
            )  # fmt: skip
            if res.returncode == 10 and limit_args:  # rclone: duration exceeded
                log.info(
                    "%s: time limit reached; the rest uploads next run", folder.name
                )
            elif res.returncode != 0:
                raise CommandError(
                    (self.config.rclone, how[0], str(folder.path), target),
                    res.returncode,
                    res.stdout,
                    res.stderr,
                )
            return

        # Clear 0-byte .lck files that rclone <= v1.76.0 fails to expire; the
        # run lock already guarantees no other bisync holds them.
        for lck in wd.glob("*.lck"):
            with contextlib.suppress(OSError):
                if lck.stat().st_size == 0:
                    lck.unlink(missing_ok=True)
        if not any(p.is_file() for p in folder.path.rglob("*")):
            remote = self.rclone(
                "lsf",
                "-R",
                "--files-only",
                "--filter-from",
                filters,
                target,
                check=False,
            )
            if remote.returncode != 0 or not remote.stdout.strip():
                return

        flags = (
            "--filters-file", filters, "--workdir", str(wd),
            "--resilient", "--recover", "--max-lock", "2h",
            "--conflict-resolve", "newer", "--conflict-loser", "num",
            "--conflict-suffix", f"conflict-from-{self.config.host}-",
            "--suffix-keep-extension", "--max-delete", str(folder.max_delete), *retries,
            "--compare", "size,checksum",
        )  # fmt: skip
        if self.config.trash_days > 0:
            trash = folder.trash(self.config.state)
            if trash.resolve().is_relative_to(folder.path.resolve()):
                log.warning(
                    "%s: its trash would be inside it; keeping none", folder.name
                )
            else:
                # Local files that bisync deletes or replaces with another
                # machine's version are moved here, by day, not lost.
                trash = trash / date.today().isoformat()
                trash.mkdir(parents=True, exist_ok=True)
                flags += ("--backup-dir1", self.local(trash))
        if not self._has_baseline(wd):
            self._join(folder, target)
            if self.deadline is not None and not self._upload_first(folder, target):
                return
            # With everything uploaded, this only records the baseline, so
            # the time limit does not stop it.
            self.rclone(
                "bisync",
                self.local(folder.path),
                target,
                *flags,
                "--resync",
                "--resync-mode",
                "path1",
            )
            return

        res, stopped = self.bisync_until_deadline(
            self.local(folder.path), target, *flags
        )
        combined = f"{res.stdout}{res.stderr}"
        if stopped and self._has_baseline(wd):
            log.info("%s: time limit reached; the rest syncs next run", folder.name)
            return
        if res.returncode == 0:
            for line in combined.splitlines():
                # bisync runs with -v so the deadline can follow it; its
                # INFO lines are not worth a log line each.
                if line and "NOTICE" not in line and "INFO" not in line:
                    print(line, file=sys.stderr, flush=True)
            return
        if "all files were changed" in combined:
            dry = self.rclone(
                "bisync",
                self.local(folder.path),
                target,
                *flags,
                "--dry-run",
                "--force",
                check=False,
            )
            if (
                dry.returncode == 0
                and "Queue delete" not in f"{dry.stdout}{dry.stderr}"
            ):
                log.info(
                    "%s: every file changed on one side and none is deleted; syncing",
                    folder.name,
                )
                self.rclone(
                    "bisync", self.local(folder.path), target, *flags, "--force"
                )
                return
        raise CommandError(
            (self.config.rclone, "bisync", str(folder.path), target),
            res.returncode,
            res.stdout,
            res.stderr,
        )

    def _upload_first(self, folder: Folder, target: str) -> bool:
        """Before a time-limited join: upload what the branch lacks.

        Compared by the checksums the listing carries, a repeat costs no
        request per file, so a first upload cut short by the limit resumes
        where it stopped. Returns whether everything is uploaded.
        """
        left = self.transfer_time() or 1.0
        res = self.rclone(
            "copy", self.local(folder.path), target, "--filter-from", str(folder.filters),
            "--checksum", "--retries", "5", "--low-level-retries", "20",
            "--max-duration", f"{max(round(left), 1)}s", "--cutoff-mode", "soft",
            "--stats-log-level", "NOTICE", "--stats", "0", check=False,
        )  # fmt: skip
        if res.returncode == 10:  # rclone: duration exceeded
            log.info(
                "%s: time limit reached; the first upload continues next run",
                folder.name,
            )
            return False
        if res.returncode != 0:
            raise CommandError(
                (self.config.rclone, "copy", str(folder.path), target),
                res.returncode,
                res.stdout,
                res.stderr,
            )
        return True

    @staticmethod
    def _has_baseline(wd: Path) -> bool:
        """Whether bisync's last listings exist and describe a non-empty folder."""
        return any(
            p1.with_name(p1.name.replace(".path1.lst", ".path2.lst")).exists()
            and any(
                ln and not ln.startswith("#")
                for ln in p1.read_text(encoding="utf-8", errors="replace").splitlines()
            )
            for p1 in wd.glob("*.path1.lst")
        )

    def _join(self, folder: Folder, target: str) -> None:
        """First sync: take what the branch has, keeping both copies of a clash."""
        filters = str(folder.filters)
        for stale in folder.workdir(self.config.state).glob("*.lst*"):
            stale.unlink(missing_ok=True)
        self.rclone(
            "copy",
            target,
            str(folder.path),
            "--filter-from",
            filters,
            "--ignore-existing",
        )
        # Through the checksum cache, which this fills for the runs after.
        chk = self.rclone(
            "check",
            self.local(folder.path),
            target,
            "--filter-from",
            filters,
            "--differ",
            "-",
            check=False,
        )
        if chk.returncode not in (0, 1):
            raise CommandError(
                (self.config.rclone, "check", str(folder.path), target),
                chk.returncode,
                chk.stdout,
                chk.stderr,
            )
        for rel in filter(None, map(str.strip, chk.stdout.splitlines())):
            self.rclone(
                "copyto",
                f"{target}/{rel}",
                str(folder.path / conflict_name(rel, "the server")),
            )
        log.info("%s: joined", folder.name)

    def commit(self, folder: Folder, committed: list[str]) -> None:
        if not (diff := tuple(filter(folder.owns, self.api.diff(self.mine)))):
            return
        counts = Counter(c.kind for c in diff)
        meta = {
            "host": self.config.host,
            "folder": folder.name,
            **{
                str(k): counts[k]
                for k in (ChangeKind.ADDED, ChangeKind.CHANGED, ChangeKind.REMOVED)
            },
        }
        self.api.commit(
            self.mine, commit_message(folder.name, self.config.host, diff), meta
        )
        log.info("%s: %s", folder.name, summarize(diff))
        committed.append(folder.name)

    def _report(self, what: str, exc: SyncError) -> None:
        """Log a failed step, first failing over if the server dropped out."""
        self.ensure_reachable()
        if isinstance(exc, CommandError) and exc.output.strip():
            print(exc.output.rstrip(), file=sys.stderr, flush=True)
        log.error("%s failed: %s", what, exc)

    def _prepare(self) -> None:
        if not self.api.branch_exists(self.mine):
            self.api.branch_create(self.mine, self.config.branch)

    def sync(self, selected: Sequence[Folder]) -> Exit:
        committed: list[str] = []
        self.failing_over(self._prepare)
        self.failing_over(lambda: self._recover_uncommitted(committed))
        self.failing_over(self.catch_up)

        if self.config.trash_days > 0:
            self.prune_trash()
        failed = False
        rotation = self.config.state / "next-folder"
        if self.deadline is not None:
            # Start where the last run's time ran out, so a large folder
            # cannot keep the ones after it waiting.
            with contextlib.suppress(OSError):
                first = rotation.read_text(encoding="utf-8").strip()
                names = [f.name for f in selected]
                if first in names:
                    at = names.index(first)
                    selected = (*selected[at:], *selected[:at])
        started: Folder | None = None
        for folder in selected:
            if self.time_left() == 0.0:
                log.info("time limit reached; %s waits for the next run", folder.name)
                continue
            started = folder
            try:
                self.transfer(folder)
                self.commit(folder, committed)
            except SyncError as exc:
                self._report(folder.name, exc)
                failed = True

        if self.deadline is not None and started is not None:
            if self.time_left() == 0.0:
                names = [f.name for f in selected]
                after = names[(names.index(started.name) + 1) % len(names)]
                rotation.write_text(after, encoding="utf-8")
            else:
                rotation.unlink(missing_ok=True)

        if unmerged := self.failing_over(
            lambda: self.api.diff(self.config.branch, self.mine)
        ):
            names = (
                sorted(set(committed))
                if committed
                else sorted({c.path.split("/", 1)[0] for c in unmerged})
            )
            msg = f"{self.config.host}: {', '.join(names)}"
            for delay in (5, 10, None):
                try:
                    self.merge_in(self.mine, self.config.branch, msg)
                    log.info("merged into %s", self.config.branch)
                    break
                except SyncError as exc:
                    if delay is None:
                        self._report(f"merging into {self.config.branch}", exc)
                        failed = True
                    else:
                        self.ensure_reachable()
                        time.sleep(delay)

        return Exit.FAILURE if failed else Exit.OK


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        prog="lakefs-sync",
        description="Keep local folders in step with a lakeFS branch.",
    )
    parser.add_argument("--config", required=True, type=Path, help="JSON config file.")
    parser.add_argument("-v", "--verbose", action="store_true", help="Debug logging.")
    parser.add_argument("folders", nargs="*", metavar="FOLDER", help="Folder names.")
    args = parser.parse_args(argv)

    handler = logging.StreamHandler(sys.stderr)
    handler.setFormatter(
        logging.Formatter("%(asctime)s %(message)s", "%Y-%m-%d %H:%M:%S")
    )
    log.handlers, log.propagate = [handler], False
    log.setLevel(logging.DEBUG if args.verbose else logging.INFO)

    try:
        config = Config.from_file(args.config)
        with run_lock(config.state / "run.lock") as acquired:
            if not acquired:
                log.info(
                    "another lakefs-sync run is in progress; leaving this one to it"
                )
                return Exit.OK
            selected = config.select_folders(args.folders)
            session = SyncSession(
                config, Credentials.from_file(config.credentials_file)
            )
            session.connect()
            return session.sync(selected)
    except CommandError as exc:
        if exc.output.strip():
            print(exc.output.rstrip(), file=sys.stderr, flush=True)
        log.error("%s", exc)
        return exc.exit_code
    except SyncError as exc:
        if exc.exit_code is Exit.USAGE:
            print(exc, file=sys.stderr)
        else:
            log.error("%s", exc)
        return exc.exit_code
    except KeyboardInterrupt:
        return Exit.INTERRUPTED


if __name__ == "__main__":
    raise SystemExit(main())
