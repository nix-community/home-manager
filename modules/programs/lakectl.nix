{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.lakectl;
  settings = (pkgs.formats.yaml { }).generate "lakectl-config.yaml" cfg.settings;
  xdg = config.home.preferXdgDirectories;
in
{
  meta.maintainers = [ lib.maintainers.philocalyst ];

  options.programs.lakectl = {
    enable = lib.mkEnableOption "lakectl";

    package = lib.mkPackageOption pkgs "lakectl" { nullable = true; };

    settings = lib.mkOption {
      inherit ((pkgs.formats.yaml { })) type;
      default = { };
      example = {
        server.endpoint_url = "https://lakefs.example.com";
        local.skip_non_regular_files = true;
      };
      description = ''
        Configuration written to {file}`~/.lakectl.yaml`, where lakectl
        looks for it. With {option}`home.preferXdgDirectories`, it is
        written to {file}`$XDG_CONFIG_HOME/lakectl/config.yaml` instead, and
        `LAKECTL_CONFIG_FILE` points lakectl to it.

        See <https://docs.lakefs.io/latest/reference/cli/#lakectl-configuration>
        for the full list of options.

        The file is in the Nix store, which every user can read. Keep the
        credentials out of it: lakectl also reads them from
        `LAKECTL_CREDENTIALS_ACCESS_KEY_ID` and
        `LAKECTL_CREDENTIALS_SECRET_ACCESS_KEY`.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = lib.optional (cfg.package != null) cfg.package;
    home.sessionVariables.LAKECTL_CONFIG_FILE = lib.mkIf (
      xdg && cfg.settings != { }
    ) "${config.xdg.configHome}/lakectl/config.yaml";
    xdg.configFile."lakectl/config.yaml" = lib.mkIf (xdg && cfg.settings != { }) { source = settings; };
    home.file.".lakectl.yaml" = lib.mkIf (!xdg && cfg.settings != { }) { source = settings; };
  };
}
