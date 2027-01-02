# Adapted from https://github.com/anomalyco/hex/blob/v3.4.0/nix/hm-module.nix.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.anomaly-hex;
  json = pkgs.formats.json { };
  inherit (pkgs.stdenv.hostPlatform) isLinux;
  supportDir = "${config.xdg.dataHome}/hex";
  hex = lib.getExe cfg.package;

  waitForSession = pkgs.writeShellApplication {
    name = "hex-wait-for-session";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gnugrep
      pkgs.xprop
    ];
    text = ''
      for ((attempt = 0; attempt < 30; attempt++)); do
        if [[ -n "''${WAYLAND_DISPLAY:-}" ]]; then
          case "$WAYLAND_DISPLAY" in
            /*) socket="$WAYLAND_DISPLAY" ;;
            *) socket="''${XDG_RUNTIME_DIR:-/nonexistent}/$WAYLAND_DISPLAY" ;;
          esac
          if [[ -S "$socket" ]]; then
            exit 0
          fi
        elif [[ -n "''${DISPLAY:-}" ]]; then
          # graphical-session.target can precede the window manager on NixOS/i3.
          if xprop -root _NET_SUPPORTING_WM_CHECK 2>/dev/null |
            grep -Eq 'window id # 0x0*[1-9a-fA-F][0-9a-fA-F]*'; then
            exit 0
          fi
        fi
        sleep 1
      done

      echo "Hex: no ready graphical session. Import its display environment into the systemd user manager; retrying." >&2
      exit 1
    '';
  };
in
{
  meta.maintainers = [ lib.maintainers.repparw ];

  options.programs.anomaly-hex = {
    enable = lib.mkEnableOption "Hex local voice dictation";

    package = lib.mkPackageOption pkgs "anomaly-hex" { nullable = true; };

    settings = lib.mkOption {
      type = lib.types.attrsOf json.type;
      default = { };
      example = {
        sound_effect_volume = 0.4;
        shortcut_mode = "toggle";
        "meetings.enabled" = true;
      };
      description = ''
        Settings to apply with `hex settings apply` on activation when
        {option}`programs.anomaly-hex.package` is set. Use the keys shown by
        `hex settings list`. Declared keys overwrite their saved values.
        Settings outside this set keep their saved values, including edits made
        in the Hex UI. On Linux the settings use the Hex data directory under
        {option}`xdg.dataHome`. On macOS Hex resolves its own data directory.
      '';
    };

    autostart = lib.mkEnableOption "starting Hex with the graphical session on Linux";

    systemdTarget = lib.mkOption {
      type = lib.types.str;
      default = "graphical-session.target";
      example = "sway-session.target";
      description = ''
        Systemd user target that owns the graphical session on Linux.
        The session manager must import the display environment before starting
        this target and stop the target at logout.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = lib.optionals cfg.autostart [
      (lib.hm.assertions.assertPlatform "programs.anomaly-hex.autostart" pkgs lib.platforms.linux)
      {
        assertion = cfg.package != null;
        message = "programs.anomaly-hex.autostart requires programs.anomaly-hex.package.";
      }
    ];

    home.packages = lib.mkIf (cfg.package != null) [ cfg.package ];

    home.activation.anomalyHexSettings = lib.mkIf (cfg.package != null && cfg.settings != { }) (
      lib.hm.dag.entryAfter [ "writeBoundary" "reloadSystemd" ] ''
        if ! run ${lib.optionalString isLinux "${pkgs.coreutils}/bin/env HEX_APPLICATION_SUPPORT_DIR=${lib.escapeShellArg supportDir} "}${lib.escapeShellArg hex} settings apply ${json.generate "hex-settings.json" cfg.settings}; then
          warnEcho "Hex could not apply programs.anomaly-hex.settings. See the error above."
        fi
      ''
    );

    systemd.user.services.hex = lib.mkIf (isLinux && cfg.package != null) {
      Unit = {
        Description = "Hex local voice dictation";
        After = [ cfg.systemdTarget ];
        PartOf = [ cfg.systemdTarget ];
      };

      Service = {
        Type = "notify";
        NotifyAccess = "main";
        ExecStartPre = lib.getExe waitForSession;
        ExecStart = "${hex} service";
        Environment = [ "HEX_APPLICATION_SUPPORT_DIR=${supportDir}" ];
        TimeoutStartSec = 35;
        TimeoutStopSec = 30;
        Restart = "on-failure";
        RestartSec = 5;
        UMask = "0077";
      };

      Install.WantedBy = lib.optional cfg.autostart cfg.systemdTarget;
    };
  };
}
