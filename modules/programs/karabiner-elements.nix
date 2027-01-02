{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.karabiner-elements;
  settingsFormat = pkgs.formats.json { };
  settingsPath = "${config.xdg.configHome}/karabiner/karabiner.json";

  mutableSettingsActivation = lib.hm.generators.mkImpureConfigMerger {
    inherit pkgs;
    format = "json";
    empty = "{}";
    jqOperation = "$dynamic * $static";
    path = settingsPath;
    staticSettings = settingsFormat.generate "karabiner.json" cfg.settings;
    mode = "600";
  };
in
{
  meta.maintainers = [ lib.maintainers.DamienCassou ];

  options.programs.karabiner-elements = {
    enable = lib.mkEnableOption "karabiner-elements";

    package = lib.mkPackageOption pkgs "karabiner-elements" {
      nullable = true;
    };

    mutableSettings = lib.mkOption {
      type = lib.types.bool;
      default = false;
      example = true;
      description = ''
        Whether to merge declared settings into a writable karabiner-elements.json
        configuration file during activation, preserving settings added by
        Karabiner-Elements or the user. Declared values, including arrays,
        take precedence. Removing a declaration does not remove it from the file.
        Comments and formatting are not preserved. New files have mode 0600; existing
        files retain their permissions.

        The default keeps the configuration file immutable. Switching back to
        immutable settings automatically replaces the writable file only when
        it is byte-identical to the declared settings. Changed files use Home
        Manager's normal collision and backup handling. Empty settings leave
        the file unmanaged.

        When false, Karabiner-Elements v17 will refuse to display the settings
        but things keep working as configured in Home Manager. In versions before
        v17, changing a setting in the UI will replace Home Manager's configuration.
      '';
    };

    settings = lib.mkOption {
      type = lib.types.submodule {
        freeformType = settingsFormat.type;
      };

      default = { };

      description = ''
        Configuration for Karabiner-Elements, see
        <https://karabiner-elements.pqrs.org/docs/json/>
        for supported values.

        When `config.programs.karabiner-elements.mutableSettings` is `false`, the default,
        the generated `karabiner.json` configuration file is read-only and Karabiner-Elements
        v17 will refuse to display the settings but things keep working as configured in Home
        Manager. In versions before v17, changing a setting in the UI will replace Home Manager's
        configuration.
      '';
    };

  };

  config = lib.mkIf cfg.enable {
    assertions = [
      (lib.hm.assertions.assertPlatform "programs.karabiner-elements" pkgs lib.platforms.darwin)
    ];

    home.packages = lib.mkIf (cfg.package != null) [ cfg.package ];

    home.activation = {
      karabinerElementsMutableSettings = (
        lib.mkIf (cfg.mutableSettings && cfg.settings != { }) (
          lib.hm.dag.entryAfter [ "linkGeneration" ] mutableSettingsActivation
        )
      );

      karabinerElementsImmutableSettings = lib.mkIf (!cfg.mutableSettings && cfg.settings != { }) (
        lib.hm.dag.entryBetween [ "linkGeneration" ] [ "writeBoundary" ] (
          lib.hm.generators.mkImpureConfigCleanup {
            file = config.xdg.configFile."karabiner/karabiner.json";
          }
        )
      );
    };

    xdg.configFile."karabiner/karabiner.json" = lib.mkIf (!cfg.mutableSettings && cfg.settings != { }) {
      source = settingsFormat.generate "karabiner.json" cfg.settings;
    };
  };
}
