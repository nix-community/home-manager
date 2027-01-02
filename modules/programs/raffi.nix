{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.raffi;

  yamlFormat = pkgs.formats.yaml { };
in
{
  meta.maintainers = with lib.maintainers; [ surfaceflinger ];

  options.programs.raffi = {
    enable = lib.mkEnableOption "raffi";

    package = lib.mkPackageOption pkgs "raffi" { };

    settings = lib.mkOption {
      inherit (yamlFormat) type;
      default = {
        version = 1;
      };
      example = {
        version = 1;
        general = {
          theme = "dark";
          font_size = 18;
        };
        addons.currency = {
          enabled = true;
          trigger = "$";
        };
      };
      description = ''
        Configuration written to {file}`$XDG_CONFIG_HOME/raffi/raffi.yaml`.

        See <https://chmouel.github.io/raffi/reference/yaml-schema/> for the
        available options.
      '';
    };

    systemd.enable = lib.mkEnableOption "the raffi background server as a systemd user service" // {
      default = true;
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      (lib.hm.assertions.assertPlatform "programs.raffi" pkgs lib.platforms.linux)
      {
        assertion = cfg.systemd.enable -> pkgs.stdenv.hostPlatform.isLinux;
        message = "programs.raffi.systemd.enable cannot be enabled on non-Linux platforms";
      }
    ];

    home.packages = [ cfg.package ];

    xdg.configFile."raffi/raffi.yaml" = lib.mkIf (cfg.settings != { }) {
      source = yamlFormat.generate "raffi.yaml" cfg.settings;
    };

    systemd.user.services.raffi = lib.mkIf cfg.systemd.enable {
      Unit = {
        Description = "Raffi background server";
        Documentation = [ "https://github.com/chmouel/raffi" ];
        PartOf = [ "graphical-session.target" ];
        After = [ "graphical-session.target" ];
      };
      Service = {
        ExecStart = "${lib.getExe cfg.package} --server";
        Restart = "on-failure";
        RestartSec = 5;
        # Programs launched from the window outlive a server restart.
        KillMode = "process";
        WorkingDirectory = "%h";
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
  };
}
