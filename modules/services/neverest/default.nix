{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.neverest;

  accountNames = builtins.attrNames (
    lib.filterAttrs (_: a: a.enable && a.neverest.enable) config.accounts.email.accounts
  );

  configPath = "${config.xdg.configHome}/neverest/config.toml";

  # `--init` adds accounts not yet in the store before syncing, so a newly
  # configured account needs no manual `neverest init`.
  syncCommand = lib.escapeShellArgs (
    [
      (lib.getExe config.programs.neverest.package)
      "--config"
      configPath
      "sync"
      "--init"
    ]
    ++ lib.concatMap (name: [
      "--account"
      name
    ]) accountNames
  );

  # Exit code 3 means the sync completed but left something for a person
  # (a parked conflict, a refused change), 4 that it was interrupted or
  # found the store busy and the next run resumes it. Neither is a failure.
  script = pkgs.writeShellScript "neverest-sync" ''
    set -e
    ${cfg.preExec}
    status=0
    ${syncCommand} || status=$?
    case "$status" in
      0) ;;
      3) echo "neverest: synchronized, but something needs attention" >&2 ;;
      4) echo "neverest: synchronization incomplete, the next run resumes it" >&2; exit 0 ;;
      *) exit "$status" ;;
    esac
    ${cfg.postExec}
  '';
in
{
  meta.maintainers = [ lib.maintainers.philocalyst ];

  options.services.neverest = {
    enable = lib.mkEnableOption "neverest mail synchronization service";

    frequency = lib.mkOption {
      type = lib.types.str;
      default = "hourly";
      example = "*:0/5";
      description = ''
        The interval at which neverest is run.

        On Linux this is passed to the systemd timer as {option}`OnCalendar`.
        See {manpage}`systemd.time(7)` for the format.

        ${lib.hm.darwin.intervalDocumentation}
      '';
    };

    preExec = lib.mkOption {
      type = lib.types.lines;
      default = "";
      example = "mkdir -p ~/mail";
      description = "Shell commands run before each neverest invocation.";
    };

    postExec = lib.mkOption {
      type = lib.types.lines;
      default = "";
      example = "\${pkgs.notmuch}/bin/notmuch new";
      description = "Shell commands run after each successful neverest invocation.";
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        programs.neverest.enable = true;

        assertions = [
          (lib.hm.darwin.assertInterval "services.neverest.frequency" cfg.frequency pkgs)
          {
            assertion = accountNames != [ ];
            message = "services.neverest: no account has `neverest.enable` set.";
          }
        ];
      }

      (lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
        systemd.user = {
          services.neverest = {
            Unit.Description = "neverest mail synchronization";
            Service = {
              Type = "oneshot";
              Nice = 19;
              IOSchedulingClass = "best-effort";
              IOSchedulingPriority = 7;
              IOWeight = 100;
              Restart = "no";
              LogRateLimitIntervalSec = 0;
              ExecStart = "${script}";
            };
          };

          timers.neverest = {
            Unit.Description = "neverest mail synchronization timer";
            Timer = {
              OnCalendar = cfg.frequency;
              Unit = "neverest.service";
              Persistent = true;
              RandomizedDelaySec = "1m";
            };
            Install.WantedBy = [ "timers.target" ];
          };
        };
      })

      (lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
        launchd.agents.neverest = {
          enable = true;
          config = {
            ProgramArguments = [ "${script}" ];
            ProcessType = "Background";
            Nice = 19;
            LowPriorityIO = true;
            StartCalendarInterval = lib.hm.darwin.mkCalendarInterval cfg.frequency;
            RunAtLoad = true;
            StandardOutPath = "${config.home.homeDirectory}/Library/Logs/neverest/launchd-stdout.log";
            StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/neverest/launchd-stderr.log";
          };
        };
      })
    ]
  );
}
