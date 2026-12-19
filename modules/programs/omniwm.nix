{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.omniwm;
  luaFormat = pkgs.formats.lua { };
  tomlFormat = pkgs.formats.toml { };

  # OmniWM 0.9.0 replaced `settings.toml` with `settings.luau`. Packages
  # without a version are assumed to be recent.
  version = lib.getVersion cfg.package;
  useLuau = version == "" || lib.versionAtLeast version "0.9.0";
  settingsFile = if useLuau then "settings.luau" else "settings.toml";
  settingsFormat = if useLuau then luaFormat else tomlFormat;

  # Settings from `settings.toml` that `settings.luau` no longer accepts,
  # following OmniWM's TOML importer. OmniWM cannot load a
  # `settings.luau` that contains unknown settings.
  retiredTopLevelSettings = [
    "schemaVersion"
    "monitorRoutingOverrides"
  ];
  retiredSectionSettings = {
    appearance = [ "mode" ];
    gestures = [
      "mouseMoveModifierKey"
      "mouseResizeModifierKey"
      "resizePreviewStyle"
      "adoptNativeResize"
      "adoptNativeMoveAcrossDisplays"
    ];
    niri = [
      "macOSFusion"
      "macOSFusionModifier"
      "naturalWindowDrag"
      "naturalWindowDragModifier"
      "edgePeek"
    ];
    commandPalette = [ "modifier" ];
    appTheming = [ "herdr" ];
  };

  retiredSettingsInUse =
    let
      s = cfg.settings;
      niriOverrides = s.monitorNiriOverrides or [ ];
    in
    lib.filter (name: lib.hasAttr name s) retiredTopLevelSettings
    ++ lib.concatLists (
      lib.mapAttrsToList (
        section: keys:
        map (key: "${section}.${key}") (lib.filter (key: lib.hasAttrByPath [ section key ] s) keys)
      ) retiredSectionSettings
    )
    ++ lib.optional (
      lib.isList niriOverrides && lib.any (o: o ? edgePeek) niriOverrides
    ) "monitorNiriOverrides[].edgePeek";
in
{
  meta.maintainers = with lib.maintainers; [ davsanchez ];

  options.programs.omniwm = {
    enable = lib.mkEnableOption "OmniWM window manager";

    package = lib.mkPackageOption pkgs "omniwm" { };

    launchd = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to manage OmniWM with a launchd agent.";
      };

      keepAlive = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether the launchd agent should be kept alive.";
      };
    };

    settings = lib.mkOption {
      type = with lib.types; either path luaFormat.type;
      default = { };
      example = lib.literalExpression ''
        # Attrset (serialized to Luau, or TOML for OmniWM < 0.9.0)
        {
          general = {
            updateChecksEnabled = false;
          };
        }

        # Or a path to an existing Luau (or TOML) file
        ./omniwm-settings.luau
      '';
      description = ''
        OmniWM settings written to
        {file}`$XDG_CONFIG_HOME/omniwm/settings.luau` for OmniWM 0.9.0
        or later, or {file}`$XDG_CONFIG_HOME/omniwm/settings.toml` for
        older versions, chosen from the version of
        {option}`programs.omniwm.package`.

        Either a path to a file in the matching format or an attrset that
        will be serialized to a Luau table (TOML for older versions).
        The path form is useful when the file is managed as a template
        (e.g. in a dotfiles repository), since OmniWM rewrites this
        file from its GUI and replaces symlinks with regular files.

        See <https://github.com/BarutSRB/OmniWM> for configuration
        details.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      (lib.hm.assertions.assertPlatform "programs.omniwm" pkgs lib.platforms.darwin)
    ];

    warnings =
      lib.optional (useLuau && !lib.hm.strings.isPathLike cfg.settings && retiredSettingsInUse != [ ])
        ''
          programs.omniwm.settings contains settings that OmniWM 0.9.0 and
          later no longer accept in settings.luau:

            ${lib.concatStringsSep "\n  " retiredSettingsInUse}

          OmniWM cannot load a settings.luau that contains unknown
          settings. Remove these settings or move them to their
          replacements, see <https://github.com/BarutSRB/OmniWM>.
        '';

    home.packages = [ cfg.package ];

    launchd.agents.omniwm = {
      inherit (cfg.launchd) enable;
      config = {
        Program = "${cfg.package}/Applications/OmniWM.app/Contents/MacOS/OmniWM";
        KeepAlive = cfg.launchd.keepAlive;
        RunAtLoad = true;
        StandardOutPath = "/tmp/omniwm.log";
        StandardErrorPath = "/tmp/omniwm.err.log";
      };
    };

    # OmniWM rewrites the settings file from the GUI, replacing this
    # symlink with a regular file. `force = true` makes the next switch
    # re-link the declarative template (from the Nix store) over that
    # file instead of failing with a clobber error. The template is the
    # source of truth: any GUI change you want to keep must be mirrored
    # into it.
    xdg.configFile."omniwm/${settingsFile}" = lib.mkIf (cfg.settings != { }) {
      source =
        if lib.hm.strings.isPathLike cfg.settings then
          cfg.settings
        else
          settingsFormat.generate "omniwm-${settingsFile}" cfg.settings;
      force = true;
    };
  };
}
