{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.rbw;

  jsonFormat = pkgs.formats.json { };

  inherit (lib) mkOption types;

  settingsModule = types.submodule {
    freeformType = jsonFormat.type;
    options = {
      email = mkOption {
        type = types.str;
        example = "name@example.com";
        description = "The email address for your bitwarden account.";
      };

      base_url = mkOption {
        type = with types; nullOr str;
        default = null;
        example = "https://bitwarden.example.com/";
        description = "The base-url for a self-hosted bitwarden installation.";
      };

      identity_url = mkOption {
        type = with types; nullOr str;
        default = null;
        example = "https://identity.example.com/";
        description = "The identity url for your bitwarden installation.";
      };

      lock_timeout = mkOption {
        type = types.ints.unsigned;
        default = 3600;
        example = 300;
        description = ''
          The amount of time that your login information should be cached.
        '';
      };

      pinentry = mkOption {
        type = types.nullOr types.package;
        example = lib.literalExpression "pkgs.pinentry-gnome3";
        default = null;
        description = ''
          Which pinentry interface to use. Beware that
          `pinentry-gnome3` may not work on non-Gnome
          systems. You can fix it by adding the following to your
          system configuration:
          ```nix
          services.dbus.packages = [ pkgs.gcr_3 ];
          ```
        '';
        # we want the program in the config
        apply = val: if val == null then val else lib.getExe val;
      };
    };
  };

  configDir =
    if pkgs.stdenv.hostPlatform.isDarwin then "Library/Application Support" else config.xdg.configHome;

  sshAgentProfileSuffix = lib.optionalString (
    cfg.ssh-agent.profile != null
  ) "-${cfg.ssh-agent.profile}";
  sshAgentSocketPath = "rbw${sshAgentProfileSuffix}/ssh-agent-socket";
  sshAgentServiceName = "rbw${sshAgentProfileSuffix}-agent";
in
{
  meta.maintainers = with lib.maintainers; [ ambroisie ];

  options.programs.rbw = {
    enable = lib.mkEnableOption "rbw, a CLI Bitwarden client";

    package = lib.mkPackageOption pkgs "rbw" {
      extraDescription = ''
        Package providing the {command}`rbw` tool and its
        {command}`rbw-agent` daemon.
      '';
    };

    settings = mkOption {
      type = types.nullOr settingsModule;
      default = null;
      example = lib.literalExpression ''
        {
          email = "name@example.com";
          lock_timeout = 300;
          pinentry = pkgs.pinentry-gnome3;
        }
      '';
      description = ''
        rbw configuration, if not defined the configuration will not be
        managed by Home Manager.
      '';
    };

    ssh-agent = mkOption {
      type = types.submodule {
        options = {
          enabled = mkOption {
            type = types.bool;
            default = false;
            description = "Whether to set the environment variables needed to use rbw as an SSH agent.";
          };

          profile = mkOption {
            type = types.nullOr types.str;
            default = null;
            description = "rbw profile to use; null selects the default one.";
          };
        };
      };
      default = { };
      description = "rbw SSH-agent integration settings.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ];

    home.file."${configDir}/rbw/config.json" = lib.mkIf (cfg.settings != null) {
      source = jsonFormat.generate "rbw-config.json" (lib.filterAttrs (_: v: v != null) cfg.settings);
    };

    sshAuthSock = lib.mkIf cfg.ssh-agent.enabled {
      enable = true;
      initialization = {
        bash = ''export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/${sshAgentSocketPath}"'';
        fish = ''set -x SSH_AUTH_SOCK "$XDG_RUNTIME_DIR/${sshAgentSocketPath}"'';
        nushell = ''$env.SSH_AUTH_SOCK = $"($env.XDG_RUNTIME_DIR)/${sshAgentSocketPath}"'';
      };
      systemd.socketProviderUnit = "${sshAgentServiceName}.service";
    };

    systemd.user.services.${sshAgentServiceName} = lib.mkIf cfg.ssh-agent.enabled {
      Unit = {
        Description =
          if cfg.ssh-agent.profile == null then
            "Unofficial Bitwarden CLI Agent (Default Profile)"
          else
            "Unofficial Bitwarden CLI Agent (Profile ${cfg.ssh-agent.profile})";
        Documentation = "man:rbw-agent(1)";
      };
      Service = {
        Type = "exec";
        ExecStart = "${lib.getExe' cfg.package "rbw-agent"} --no-daemonize";
        Restart = "on-failure";
        Environment = lib.optional (cfg.ssh-agent.profile != null) "RBW_PROFILE=${cfg.ssh-agent.profile}";
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
  };
}
