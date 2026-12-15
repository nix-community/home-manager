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

  config = lib.mkIf cfg.enable {
    home.packages = lib.mkIf (cfg.package != null) [ cfg.package ];

    home.file = {
      ".vibe/config.toml".source = settingsFormat.generate "config.toml" cfg.settings;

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
  };
}
