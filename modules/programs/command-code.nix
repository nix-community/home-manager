{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.command-code;
  jsonFormat = pkgs.formats.json { };
in
{
  meta.maintainers = [ lib.maintainers.karaolidis ];

  options.programs.command-code = {
    enable = lib.mkEnableOption "Command Code, an AI coding agent";

    package = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = null;
      description = ''
        The Command Code package to install. Set this to a package from an
        overlay or another source, since nixpkgs does not currently provide
        {command}`command-code`.
      '';
    };

    settings = lib.mkOption {
      type = jsonFormat.type;
      default = { };
      example = lib.literalExpression ''
        {
          model = "command-code";
          theme = "dark";
          compactMode = "default";
        }
      '';
      description = ''
        Configuration written to {file}`~/.commandcode/config.json`.
        For available settings see <https://commandcode.ai/docs/settings>.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = lib.mkIf (cfg.package != null) [ cfg.package ];

    home.file.".commandcode/config.json".source = jsonFormat.generate "config.json" cfg.settings;
  };
}
