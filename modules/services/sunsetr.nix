{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.sunsetr;
  tomlFormat = pkgs.formats.toml { };
in
{
  meta.maintainers = with lib.maintainers; [ surfaceflinger ];

  options.services.sunsetr = {
    enable = lib.mkEnableOption "sunsetr, a blue light filter for Wayland with smooth transitions";

    package = lib.mkPackageOption pkgs "sunsetr" { };

    settings = lib.mkOption {
      inherit (tomlFormat) type;
      default = { };
      example = {
        transition_mode = "static";
        static_temp = 5500;
        smoothing = true;
      };
      description = ''
        Configuration written to
        {file}`$XDG_CONFIG_HOME/sunsetr/sunsetr.toml`.
        See <https://psi4j.github.io/sunsetr/configuration/> for the full
        list of options.
      '';
    };

    presets = lib.mkOption {
      type = lib.types.attrsOf tomlFormat.type;
      default = { };
      example = {
        day = {
          transition_mode = "static";
          static_temp = 6500;
        };
      };
      description = ''
        Presets written to
        {file}`$XDG_CONFIG_HOME/sunsetr/presets/<name>/sunsetr.toml`.
        See <https://psi4j.github.io/sunsetr/presets/> for details.
      '';
    };

    systemdTarget = lib.mkOption {
      type = lib.types.str;
      default = config.wayland.systemd.target;
      defaultText = lib.literalExpression "config.wayland.systemd.target";
      description = ''
        Systemd target to bind to.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      (lib.hm.assertions.assertPlatform "services.sunsetr" pkgs lib.platforms.linux)
    ];

    home.packages = [ cfg.package ];

    xdg.configFile = {
      "sunsetr/sunsetr.toml" = lib.mkIf (cfg.settings != { }) {
        source = tomlFormat.generate "sunsetr.toml" cfg.settings;
      };
    }
    // lib.mapAttrs' (
      name: preset:
      lib.nameValuePair "sunsetr/presets/${name}/sunsetr.toml" {
        source = tomlFormat.generate "sunsetr-preset-${name}.toml" preset;
      }
    ) cfg.presets;

    systemd.user.services.sunsetr = {
      Unit = {
        Description = "Blue light filter for Wayland with smooth transitions";
        After = [ cfg.systemdTarget ];
        PartOf = [ cfg.systemdTarget ];
        ConditionEnvironment = "WAYLAND_DISPLAY";
      };

      Service = {
        ExecStart = lib.getExe cfg.package;
        Restart = "on-failure";
        RestartSec = 30;
        Slice = "background.slice";
      };

      Install = {
        WantedBy = [ cfg.systemdTarget ];
      };
    };
  };
}
