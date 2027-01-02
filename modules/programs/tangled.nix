{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    mkIf
    mkEnableOption
    mkPackageOption
    mkOption
    ;

  cfg = config.programs.tangled;
  tomlFormat = pkgs.formats.toml { };
in
{
  meta.maintainers = [ lib.maintainers.esteve ];

  options.programs.tangled = {
    enable = mkEnableOption "the Tangled command line tool";

    package = mkPackageOption pkgs "tangled-cli" { nullable = true; };

    settings = mkOption {
      inherit (tomlFormat) type;
      default = { };
      example = lib.literalExpression ''
        {
          repo.default-knot = "knot1.tangled.sh";
          ui = {
            pager = [ "less" "-FRX" ];
            hyperlinks = "always";
          };
        }
      '';
      description = ''
        Configuration written to {file}`$XDG_CONFIG_HOME/tangled/config.toml`.
        Run `tangled config list --include-defaults` to see every option.
      '';
    };
  };

  config = mkIf cfg.enable {
    home.packages = mkIf (cfg.package != null) [ cfg.package ];

    xdg.configFile."tangled/config.toml" = mkIf (cfg.settings != { }) {
      source = tomlFormat.generate "tangled-config.toml" cfg.settings;
    };
  };
}
