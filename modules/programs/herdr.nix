{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib) mkIf mkOption;

  cfg = config.programs.herdr;
  claudeCodeCfg = config.programs.claude-code;

  tomlFormat = pkgs.formats.toml { };
  generatedSettings = tomlFormat.generate "herdr-settings.toml" cfg.settings;
  # Match the merger's TOML serialization so unchanged mutable files can be
  # replaced by a store link when mutableSettings is disabled.
  settingsSource = pkgs.runCommand "herdr-config.toml" { } ''
    settings="$(${lib.getExe pkgs.jaq} --from toml --to toml '.' ${generatedSettings})"
    printf '%s\n' "$settings" > "$out"
  '';
  settingsPath = "${config.xdg.configHome}/herdr/config.toml";

  mutableSettingsActivation = lib.hm.generators.mkImpureConfigMerger {
    inherit pkgs;
    format = "toml";
    empty = "{}";
    jqOperation = "$dynamic * $static";
    path = settingsPath;
    staticSettings = settingsSource;
    mode = "600";
  };

  herdrBin = if cfg.package == null then "herdr" else lib.escapeShellArg (lib.getExe cfg.package);
  reloadConfig = "${herdrBin} server reload-config || true";

  # `herdr integration status` looks for the hook at this path.
  claudeCodeHook = "${claudeCodeCfg.configDir}/hooks/herdr-agent-state.sh";
in
{
  meta.maintainers = [ lib.maintainers.amadejkastelic ];

  options.programs.herdr = {
    enable = lib.mkEnableOption "Herdr";

    package = lib.mkPackageOption pkgs "herdr" { nullable = true; };

    mutableSettings = mkOption {
      type = lib.types.bool;
      default = false;
      example = true;
      description = ''
        Whether to merge declared settings into a writable Herdr configuration
        file during activation, preserving settings added by Herdr or the user.
        Declared values, including arrays, take precedence. Removing a
        declaration does not remove it from the file. Comments and formatting
        are not preserved. New files have mode 0600; existing files retain
        their permissions.

        The default keeps the configuration file immutable. Switching back to
        immutable settings automatically replaces the writable file only when
        it is byte-identical to the declared settings. Changed files use Home
        Manager's normal collision and backup handling. Empty settings leave
        the file unmanaged.
      '';
    };

    settings = mkOption {
      inherit (tomlFormat) type;
      default = { };
      example = {
        onboarding = false;
        terminal = {
          default_shell = "nu";
          shell_mode = "auto";
          new_cwd = "follow";
        };
        theme = {
          name = "catppuccin";
          auto_switch = true;
          light_name = "catppuccin-latte";
          dark_name = "catppuccin";
        };
        ui = {
          sidebar_width = 32;
          agent_panel_sort = "priority";
          toast.delivery = "herdr";
          sound.enabled = true;
        };
        keys.prefix = "ctrl+b";
        keys.command = [
          {
            key = "prefix+l";
            type = "plugin_action";
            command = "example.layout.apply";
            description = "apply layout";
          }
        ];
      };
      description = ''
        Configuration written to {file}`$XDG_CONFIG_HOME/herdr/config.toml`.
        See <https://herdr.dev/docs/configuration/> for the full list of options.
      '';
    };

    integrations.claude-code.enable = mkOption {
      type = lib.types.bool;
      default = false;
      example = true;
      description = ''
        Whether to install Herdr's Claude Code integration, as
        {command}`herdr integration install claude` would. This links the hook
        script shipped with {option}`programs.herdr.package` and registers it
        in {option}`programs.claude-code.settings`.

        Requires {option}`programs.claude-code.enable`.
      '';
    };
  };

  config = mkIf cfg.enable {
    assertions = mkIf cfg.integrations.claude-code.enable [
      {
        assertion = claudeCodeCfg.enable;
        message = ''
          `programs.herdr.integrations.claude-code.enable` requires
          `programs.claude-code.enable`, which manages the settings file the
          hook is registered in.
        '';
      }
      {
        assertion = cfg.package != null;
        message = ''
          `programs.herdr.integrations.claude-code.enable` requires
          `programs.herdr.package`, which provides the hook script.
        '';
      }
    ];

    # Mirrors the registration written by `herdr integration install claude`.
    programs.claude-code.settings = mkIf cfg.integrations.claude-code.enable {
      hooks.SessionStart = [
        {
          matcher = "^(startup|resume|clear|compact|fork)$";
          hooks = [
            {
              type = "command";
              command = "bash ${lib.escapeShellArg claudeCodeHook} session";
              timeout = 10;
            }
          ];
        }
      ];
    };

    home = {
      file = mkIf (cfg.integrations.claude-code.enable && cfg.package != null) {
        ${claudeCodeHook}.source = "${cfg.package}/share/herdr/integrations/claude/herdr-agent-state.sh";
      };

      packages = mkIf (cfg.package != null) [ cfg.package ];

      activation.herdrMutableSettings = lib.mkIf (cfg.mutableSettings && cfg.settings != { }) (
        lib.hm.dag.entryAfter [ "linkGeneration" ] (
          mutableSettingsActivation
          + ''
            run ${reloadConfig}
          ''
        )
      );

      activation.herdrImmutableSettings = lib.mkIf (!cfg.mutableSettings && cfg.settings != { }) (
        lib.hm.dag.entryBetween [ "linkGeneration" ] [ "writeBoundary" ] (
          lib.hm.generators.mkImpureConfigCleanup {
            file = config.xdg.configFile."herdr/config.toml";
          }
        )
      );
    };

    xdg.configFile."herdr/config.toml" = mkIf (!cfg.mutableSettings && cfg.settings != { }) {
      source = settingsSource;
      onChange = reloadConfig;
    };
  };
}
