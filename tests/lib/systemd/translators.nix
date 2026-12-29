{ lib, pkgs, ... }:

let
  inherit (lib.hm.systemd) envToList toHmIni toHmIniSocket;

  unitResult = toHmIni {
    description = "Test service";
    documentation = [ "man:test(1)" ];
    requires = [ "dep.service" ];
    wants = [ "opt.service" ];
    upholds = [ "upheld.service" ];
    after = [
      "network.target"
      "multi-user.target"
    ];
    before = "multi-user.target";
    bindsTo = [ "other.service" ];
    partOf = [ "target.service" ];
    conflicts = [ "conflict.service" ];
    requisite = [ "req.service" ];
    onFailure = [ "failed.service" ];
    onSuccess = [ "success.service" ];
    unitConfig = {
      ConditionPathExists = "/tmp/flag";
    };
    serviceConfig = {
      Type = "simple";
      Environment = "EXISTING=1";
    };
    environment = {
      FOO = "bar";
      OMITTED = null;
    };
    wantedBy = [ "multi-user.target" ];
    requiredBy = [ "multi-user.target" ];
  };

  emptyResult = toHmIni {
    description = "";
    wants = [ ];
    partOf = null;
    serviceConfig = {
      Environment = "KEEP=1";
    };
    environment = {
      ONLY_NULL = null;
    };
  };

  socketResult = toHmIniSocket {
    description = "Test socket";
    listenStreams = [ "/run/test.sock" ];
    listenDatagrams = [ "/run/test.dgram" ];
    socketConfig = {
      ListenStream = "/run/existing.sock";
      SocketMode = "0600";
    };
    wantedBy = [ "sockets.target" ];
  };

  envResult = envToList {
    INT = 42;
    OMITTED = null;
    PATH = ./default.nix;
    PKG = pkgs.emptyDirectory;
    STR = "hello";
  };

  expected = pkgs.writeText "systemd-translators.expected" (
    builtins.toJSON {
      unit = {
        Unit = {
          Description = "Test service";
          Documentation = [ "man:test(1)" ];
          Requires = [ "dep.service" ];
          Wants = [ "opt.service" ];
          Upholds = [ "upheld.service" ];
          After = [
            "network.target"
            "default.target"
          ];
          Before = "default.target";
          BindsTo = [ "other.service" ];
          PartOf = [ "target.service" ];
          Conflicts = [ "conflict.service" ];
          Requisite = [ "req.service" ];
          OnFailure = [ "failed.service" ];
          OnSuccess = [ "success.service" ];
          ConditionPathExists = "/tmp/flag";
        };
        Service = {
          Type = "simple";
          Environment = [
            "EXISTING=1"
            "FOO=bar"
          ];
        };
        Install = {
          WantedBy = [ "default.target" ];
          RequiredBy = [ "default.target" ];
        };
      };
      empty = {
        Unit = { };
        Service = {
          Environment = "KEEP=1";
        };
        Install = { };
      };
      socket = {
        Unit = {
          Description = "Test socket";
        };
        Socket = {
          ListenStream = [
            "/run/existing.sock"
            "/run/test.sock"
          ];
          ListenDatagram = [ "/run/test.dgram" ];
          SocketMode = "0600";
        };
        Install = {
          WantedBy = [ "sockets.target" ];
        };
      };
      env = [
        "INT=42"
        "PATH=${./default.nix}"
        "PKG=${pkgs.emptyDirectory}"
        "STR=hello"
      ];
    }
  );

  actual = pkgs.writeText "systemd-translators.actual" (
    builtins.toJSON {
      unit = unitResult;
      empty = emptyResult;
      socket = socketResult;
      env = envResult;
    }
  );
in
{
  assertions = [
    {
      assertion =
        builtins.getContext (builtins.elemAt envResult 1) == builtins.getContext "${./default.nix}";
      message = "envToList must preserve store context for path values.";
    }
  ];

  nmt.script = ''
    assertFileContent ${actual} ${expected}
  '';
}
