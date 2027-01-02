{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib)
    literalExpression
    mkIf
    mkOption
    mkPackageOption
    mkEnableOption
    ;

  cfg = config.programs.syft;

  yamlFormat = pkgs.formats.yaml { };
in
{
  meta.maintainers = with lib.hm.maintainers; [ dosten ];

  options.programs.syft = {
    enable = mkEnableOption "Syft";
    package = mkPackageOption pkgs "syft" { nullable = true; };
    settings = mkOption {
      inherit (yamlFormat) type;
      default = { };
      defaultText = literalExpression "{ }";
      example = literalExpression ''
        {
          check-for-app-update = false;
        }
      '';
      description = ''
        Configuration written to {file}`$XDG_CONFIG_HOME/syft/config.yaml`.
        See <https://oss.anchore.com/docs/reference/syft/configuration/> for supported values.
      '';
    };
  };

  config = mkIf cfg.enable {
    home.packages = lib.mkIf (cfg.package != null) [ cfg.package ];
    xdg.configFile."syft/config.yaml" = mkIf (cfg.settings != { }) {
      source = yamlFormat.generate "syft-config" cfg.settings;
    };
  };
}
