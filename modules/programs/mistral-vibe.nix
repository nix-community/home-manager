{
  config,
  lib,
  pkgs,
  ...
}:
let

  cfg = config.programs.mistral-vibe;

  settingsFormat = pkgs.formats.toml { };

in
{
  meta.maintainers = with lib.maintainers; [
    GaetanLepage
    mana-byte
  ];

  options.programs.mistral-vibe = {
    enable = lib.mkEnableOption "Mistral Vibe, Mistral's open-source CLI coding assistant";

    package = lib.mkPackageOption pkgs "mistral-vibe" { nullable = true; };

    mutableSettings = lib.mkOption {
      type = lib.types.bool;
      default = false;
      example = true;
      description = ''
        Whether to merge declared settings into a writable Mistral Vibe
        configuration file during activation, preserving settings added by
        Vibe or the user. Declared values take precedence.
      '';
    };

    context = lib.mkOption {
      type = lib.types.either lib.types.lines lib.types.path;
      default = "";
      example = lib.literalExpression ''
        '''
          - Prefer concise responses
          - Run the test suite after making changes
        '''
      '';
      description = ''
        Global context for Mistral Vibe.

        The value is either inline content or a path to a file. The configured
        content is written to {file}`~/.vibe/AGENTS.md`.
      '';
    };

    skills = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      example = lib.literalExpression "./skills";
      description = ''
        Custom skills for Mistral Vibe. The directory is installed under
        {file}`~/.vibe/skills` and must contain one skill directory per entry.
      '';
    };

    settings = lib.mkOption {
      inherit (settingsFormat) type;
      default = { };
      example = lib.literalExpression ''
        {
          active_model = "devstral-latest";
          tool_paths = [];

          providers = [
            {
              name = "mistral";
              backend = "mistral";
              api_base = "https://api.mistral.ai/v1";
              api_key_env_var = "MISTRAL_API_KEY";
              api_style = "openai";
            }
          ];

          models = [
            {
              name = "devstral-latest";
              provider = "mistral";
              alias = "devstral-latest";
              temperature = 0.1;
              input_price = 0.4;
              output_price = 2.0;
            }
          ];
        }
      '';
      description = ''
        Mistral Vibe configuration.
        For available settings see <https://github.com/mistralai/mistral-vibe>.
      '';
    };
  };

  config = lib.mkIf cfg.enable (
    let
      settingsPath = "${config.home.homeDirectory}/.vibe/config.toml";
      settingsSource = settingsFormat.generate "config.toml" cfg.settings;
      mutableSettingsActivation = lib.hm.generators.mkImpureConfigMerger {
        inherit pkgs;
        path = settingsPath;
        staticSettings = settingsSource;
        format = "toml";
        empty = "{}";
        jqOperation = "$dynamic * $static";
        mode = "600";
      };
    in
    {
      home.packages = lib.mkIf (cfg.package != null) [ cfg.package ];

      home.file =
        lib.optionalAttrs (!cfg.mutableSettings) {
          ".vibe/config.toml".source = settingsSource;
        }
        // {
          ".vibe/AGENTS.md" =
            if lib.isPath cfg.context then
              { source = cfg.context; }
            else
              lib.mkIf (cfg.context != "") { text = cfg.context; };
        }
        // lib.optionalAttrs (cfg.skills != null) {
          ".vibe/skills" = {
            source = cfg.skills;
            recursive = true;
          };
        };

      home.activation.mistralVibeMutableSettings = lib.mkIf cfg.mutableSettings (
        lib.hm.dag.entryAfter [ "linkGeneration" ] mutableSettingsActivation
      );
    }
  );
}
