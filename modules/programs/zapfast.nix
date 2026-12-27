{
  lib,
  pkgs,
  config,
  ...
}:
let
  inherit (lib)
    mkIf
    mkEnableOption
    mkPackageOption
    mkOption
    ;

  jsonFormat = pkgs.formats.json { };
  cfg = config.programs.zapfast;
  settingsPath =
    if pkgs.stdenv.hostPlatform.isDarwin then
      "${config.home.homeDirectory}/Library/Application Support/me.paolino.zapfast/settings.json"
    else
      "${config.xdg.configHome}/zapfast/settings.json";
  settingsFile = jsonFormat.generate "zapfast-settings.json" cfg.settings;
in
{
  meta.maintainers = [ lib.maintainers.cleboost ];

  options.programs.zapfast = {
    enable = mkEnableOption "zapfast";

    package = mkPackageOption pkgs "zapfast" { nullable = true; };

    settings = mkOption {
      inherit (jsonFormat) type;
      default = { };
      example = lib.literalExpression ''
        {
          theme = "dark";
          notifications = true;
          message_sound = "none";
          mention_sound = "none";
        }
      '';
      description = ''
        Configuration settings for ZapFast, written to
        {file}`$XDG_CONFIG_HOME/zapfast/settings.json` on Linux or
        {file}`~/Library/Application Support/me.paolino.zapfast/settings.json`
        on Darwin. Set {option}`programs.zapfast.mutableSettings` to keep
        preferences saved by ZapFast.
        See <https://zapfast.rocks/settings-and-files/> for available options.
      '';
    };

    mutableSettings = mkOption {
      type = lib.types.bool;
      default = false;
      example = true;
      description = ''
        Whether to merge declared settings into a writable ZapFast settings
        file during activation, preserving preferences saved by ZapFast.
        Declared values take precedence. Removing a declaration does not
        remove it from the file. Formatting is not preserved.

        The default links the settings file from the Nix store, so ZapFast
        replaces it with a regular file when it saves a preference. Switching
        back to immutable settings replaces the writable file only when it is
        byte-identical to the declared settings; otherwise Home Manager's
        normal collision and backup handling applies.
      '';
    };

    autostart = lib.mkOption {
      type = lib.types.bool;
      default = false;
      example = true;
      description = ''
        Whether to start ZapFast automatically on login through the XDG autostart
        mechanism. This requires {option}`xdg.autostart.enable`, which is only
        supported on Linux.
      '';
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.autostart -> config.xdg.autostart.enable;
        message = ''
          `xdg.autostart.enable` has to be enabled in order for
          `programs.zapfast.autostart` to be effective.
        '';
      }
      {
        assertion = cfg.autostart -> cfg.package != null;
        message = ''
          `programs.zapfast.autostart` requires `programs.zapfast.package` to be
          non-null for the installation of the desktop entry.
        '';
      }
    ];

    home = {
      packages = mkIf (cfg.package != null) [ cfg.package ];

      file.${settingsPath} = mkIf (!cfg.mutableSettings && cfg.settings != { }) {
        source = settingsFile;
      };

      activation = {
        zapfastMutableSettings = mkIf (cfg.mutableSettings && cfg.settings != { }) (
          lib.hm.dag.entryAfter [ "linkGeneration" ] (
            lib.hm.generators.mkImpureConfigMerger {
              inherit pkgs;
              format = "json";
              empty = "{}";
              jqOperation = "$dynamic * $static";
              path = settingsPath;
              staticSettings = settingsFile;
            }
          )
        );

        zapfastImmutableSettings = mkIf (!cfg.mutableSettings && cfg.settings != { }) (
          lib.hm.dag.entryBetween [ "linkGeneration" ] [ "writeBoundary" ] (
            lib.hm.generators.mkImpureConfigCleanup {
              file = config.home.file.${settingsPath};
            }
          )
        );
      };
    };

    xdg.autostart.entries = lib.mkIf (cfg.autostart && cfg.package != null) [
      "${cfg.package}/share/applications/zapfast.desktop"
    ];
  };
}
