{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.scooter;
  tomlFormat = pkgs.formats.toml { };

in
{
  meta.maintainers = [ lib.hm.maintainers.richardsouzza ];

  options.programs.scooter = {
    enable = lib.mkEnableOption "Scooter, an interactive find-and-replace terminal UI app";

    package = lib.mkPackageOption pkgs "scooter" { nullable = true; };

    settings = lib.mkOption {
      inherit (tomlFormat) type;
      default = { };
      example = lib.literalExpression ''
        {
          editor_open = {
            command = "vi %file +%line";
            exit = false;
          };
          preview = {
            syntax_highlighting = true;
            syntax_highlighting_theme = "base16-eighties.dark";
            wrap_text = false;
          };
          search = {
            disable_prepopulated_fields = true;
            interpret_escape_sequences = false;
          };
          keys = {
            general = {
              quit = "C-c";
              reset = "C-r";
              show_help_menu = "C-h";
            };
          };
        }
      '';
      description = ''
        Configuration written to {file}`$XDG_CONFIG_HOME/scooter/config.toml`.

        See <https://github.com/thomasschafer/scooter?tab=readme-ov-file#configuration-options> for documentation.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = lib.mkIf (cfg.package != null) [ cfg.package ];

    xdg.configFile = {
      "scooter/config.toml" = lib.mkIf (cfg.settings != { }) {
        source = tomlFormat.generate "config.toml" cfg.settings;
      };
    };
  };
}
