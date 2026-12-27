{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.ratune;
  tomlFormat = pkgs.formats.toml { };
in
{
  meta.maintainers = [ lib.maintainers.InnocentZero ];

  options.programs.ratune = {
    enable = lib.mkEnableOption "Ratune, a terminal music player for Subsonic-compatible servers";

    package = lib.mkPackageOption pkgs "ratune" { nullable = true; };

    settings = lib.mkOption {
      inherit (tomlFormat) type;
      default = { };
      example = {
        server = {
          url = "https://music.example.org";
          username = "alice";
        };
      };
      description = ''
        Settings written to {file}`$XDG_CONFIG_HOME/ratune/config.toml`.
        See the [sample configuration](https://github.com/acmagn/ratune/blob/main/docs/sample-config.toml)
        for available settings. If empty, Home Manager does not manage the file.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = lib.mkIf (cfg.package != null) [ cfg.package ];

    xdg.configFile."ratune/config.toml" = lib.mkIf (cfg.settings != { }) {
      source = tomlFormat.generate "ratune-config.toml" cfg.settings;
    };
  };
}
