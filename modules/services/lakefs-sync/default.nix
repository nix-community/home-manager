{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.lakefs-sync;
  settings = (pkgs.formats.json { }).generate "lakefs-sync.json" {
    inherit (cfg)
      host
      repository
      branch
      credentialsFile
      routes
      maxDuration
      trashDays
      ;
    state = "${config.xdg.stateHome}/lakefs-sync";
    rclone = lib.getExe cfg.rclonePackage;
    folders = lib.mapAttrsToList (name: folder: {
      inherit name;
      inherit (folder) mode maxDelete;
      path =
        if lib.hasPrefix "/" folder.path then
          folder.path
        else
          "${config.home.homeDirectory}/${folder.path}";
      filters = pkgs.writeText "${lib.strings.sanitizeDerivationName name}.filters" (
        lib.concatMapStrings (pattern: "- ${pattern}\n- ${pattern}/**\n") (cfg.exclude ++ folder.exclude)
      );
    }) cfg.folders;
  };
  command = [
    (lib.getExe cfg.package)
    "--config"
    "${settings}"
  ];
in
{
  meta.maintainers = [ lib.maintainers.philocalyst ];

  options.services.lakefs-sync = {
    enable = lib.mkEnableOption "folders kept in step with a lakeFS repository";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.writers.writePython3Bin "lakefs-sync" {
        flakeIgnore = [
          "E203"
          "E501"
          "W503"
        ];
      } ./lakefs_sync.py;
      defaultText = lib.literalMD "the engine in this module's directory";
      description = "The lakefs-sync engine.";
    };

    rclonePackage = lib.mkPackageOption pkgs "rclone" { };

    host = lib.mkOption {
      type = lib.types.strMatching "[A-Za-z0-9._-]+";
      example = "laptop";
      description = ''
        This machine's name. It names the branch the machine syncs through,
        `sync-<host>`, the commits it makes and its conflict copies.
      '';
    };

    repository = lib.mkOption {
      # lakeFS's own pattern for repository names.
      type = lib.types.strMatching "[a-z0-9][a-z0-9-]{2,62}";
      example = "files";
      description = "The lakeFS repository, which must already exist.";
    };

    branch = lib.mkOption {
      type = lib.types.strMatching "[A-Za-z0-9_][-A-Za-z0-9_]*";
      default = "main";
      description = "The branch every machine merges into.";
    };

    credentialsFile = lib.mkOption {
      type = lib.types.pathWith {
        absolute = true;
        inStore = false;
      };
      example = "/run/secrets/lakefs.json";
      description = ''
        JSON with `access_key_id` and `secret_access_key`, read at the start
        of each run. It is never copied into the Nix store.
      '';
    };

    routes = lib.mkOption {
      description = ''
        Ways to reach the lakeFS server, tried in order until one answers its
        health check. When none does the run does nothing and exits 75,
        which the service treats as success; the next run tries again.
      '';
      example = lib.literalExpression ''
        [
          { name = "lan"; endpoint = "http://lakefs.lan:8000"; }
          { name = "tailnet"; endpoint = "http://server.example.ts.net:8000"; }
        ]
      '';
      type = lib.types.nonEmptyListOf (
        lib.types.submodule {
          options = {
            name = lib.mkOption {
              type = lib.types.strMatching "[A-Za-z0-9._-]+";
              description = "Shown in the log when this route answers.";
            };
            endpoint = lib.mkOption {
              type = lib.types.strMatching "https?://[^/]+";
              description = "lakeFS's address as seen from this machine.";
            };
          };
        }
      );
    };

    exclude = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [
        "node_modules"
        "*.log"
        "/build"
      ];
      description = ''
        rclone patterns every folder leaves alone on both sides. Without a
        leading `/` a pattern matches at any depth, with one from the top of
        the folder; a matched directory goes with all it holds.
      '';
    };

    folders = lib.mkOption {
      default = { };
      description = ''
        Folders, by their name on the branch, kept in step with it by rclone
        bisync. A run commits each folder on this machine's branch, saying
        what changed, and merges into {option}`services.lakefs-sync.branch`.
        A file changed on two machines is kept twice, the other version
        beside it under a conflict name.
      '';
      example = lib.literalExpression ''
        {
          Documents = { };
          Projects.exclude = [ "target" ];
          "Recovery/''${config.services.lakefs-sync.host}" = { path = ".local/state/recovery"; mode = "push"; };
        }
      '';
      type = lib.types.attrsOf (
        lib.types.submodule (
          { name, ... }:
          {
            options = {
              path = lib.mkOption {
                type = lib.types.str;
                default = name;
                description = "The folder, absolute or relative to the home directory.";
              };
              mode = lib.mkOption {
                type = lib.types.enum [
                  "both"
                  "push"
                  "copy"
                ];
                default = "both";
                description = ''
                  `both` syncs both ways with every machine that syncs the same
                  name. `push` makes the branch exactly this folder: for data
                  only this machine writes. `copy` uploads new and changed
                  files and never deletes any from the branch, so a file can be
                  removed here once it is stored: for archives too large to
                  keep on this machine.
                '';
              };
              exclude = lib.mkOption {
                type = lib.types.listOf lib.types.str;
                default = [ ];
                description = "Patterns this folder leaves alone, besides {option}`services.lakefs-sync.exclude`.";
              };
              maxDelete = lib.mkOption {
                type = lib.types.ints.between 1 100;
                default = 50;
                description = ''
                  A run that would delete more than this share of the folder, in
                  percent, on either side, stops and changes nothing. A `copy`
                  folder never deletes.
                '';
              };
            };
          }
        )
      );
    };

    maxDuration = lib.mkOption {
      type = lib.types.nullOr lib.types.ints.positive;
      default = null;
      example = 1200;
      description = ''
        Seconds a run may spend transferring. When they run out, transfers
        under way finish, what was transferred is committed, and the rest
        continues on the next run, which starts with the folder this one
        did not finish. Each folder a run reaches gets at least a quarter of
        this for transfers, and comparing a folder's two sides is never cut
        short, so a run can take that much longer but always makes progress.
        Without a limit a large first upload holds the run, and the lock,
        until it is done.
      '';
    };

    trashDays = lib.mkOption {
      type = lib.types.ints.unsigned;
      default = 30;
      description = ''
        Days to keep local files that a sync deleted or replaced because
        another machine deleted or changed them. They are moved, by day, to
        {file}`$XDG_STATE_HOME/lakefs-sync/trash/<folder>/<date>`, never
        synced. `0` keeps none.
      '';
    };

    interval = lib.mkOption {
      type = lib.types.ints.positive;
      default = 900;
      description = "Seconds between runs.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = lib.allUnique (map (route: route.name) cfg.routes);
        message = "services.lakefs-sync.routes: names must be unique.";
      }
      (lib.hm.assertions.assertPlatform "services.lakefs-sync" pkgs lib.platforms.unix)
    ];

    home.packages = [ cfg.package ];

    xdg.configFile."lakefs-sync/config.json".source = settings;

    systemd.user = {
      services.lakefs-sync = {
        Unit.Description = "Folders kept in step with lakeFS";
        Service = {
          Type = "oneshot";
          ExecStart = lib.escapeShellArgs command;
          SuccessExitStatus = 75; # no route answered; the next run tries again
          Nice = 10;
          IOSchedulingClass = "idle";
        };
      };
      timers.lakefs-sync = {
        Unit.Description = "Folders kept in step with lakeFS";
        Timer = {
          OnStartupSec = "2min";
          OnUnitInactiveSec = "${toString cfg.interval}s";
        };
        Install.WantedBy = [ "timers.target" ];
      };
    };

    launchd.agents.lakefs-sync = {
      enable = true;
      config = {
        ProgramArguments = command;
        StartInterval = cfg.interval;
        RunAtLoad = true;
        ProcessType = "Background";
        StandardOutPath = "${config.home.homeDirectory}/Library/Logs/lakefs-sync.log";
        StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/lakefs-sync.log";
      };
    };
  };
}
