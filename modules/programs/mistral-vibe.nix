{
  config,
  lib,
  pkgs,
  ...
}:
let

  cfg = config.programs.mistral-vibe;

  settingsFormat = pkgs.formats.toml { };
  generatedSettings = settingsFormat.generate "config.toml" cfg.settings;
  settingsPath = "${config.home.homeDirectory}/.vibe/config.toml";

  mutableSettingsActivation = lib.hm.generators.mkImpureConfigMerger {
    inherit pkgs;
    format = "toml";
    empty = "{}";
    jqOperation = ''
      def mergeBy(key):
        reduce .[] as $entry ([];
          ($entry | key) as $identity
          | if ($identity | type) != "string" or $identity == "" then
              error("Mistral Vibe entries must have a non-empty string merge key")
            elif any(.[]; (. | key) == $identity) then
              map(if (. | key) == $identity then . * $entry else . end)
            else
              . + [$entry]
            end);

      $dynamic * $static
      | if ($static.providers? | type) == "array" then
          .providers = ((($dynamic.providers // []) + $static.providers) | mergeBy(.name))
        else . end
      | if ($static.models? | type) == "array" then
          .models = ((($dynamic.models // []) + $static.models) | mergeBy(.alias // .name))
        else . end
    '';
    path = settingsPath;
    staticSettings = generatedSettings;
    mode = "600";
  };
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
        configuration file during activation, preserving settings written by
        Vibe or the user. Declared values take precedence.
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
    home = {
      packages = lib.mkIf (cfg.package != null) [ cfg.package ];

      activation.mistralVibeMutableSettings = lib.mkIf (cfg.mutableSettings) (
        lib.hm.dag.entryAfter [ "linkGeneration" ] mutableSettingsActivation
      );

      activation.mistralVibeImmutableSettings = lib.mkIf (!cfg.mutableSettings) (
        lib.hm.dag.entryBetween [ "linkGeneration" ] [ "writeBoundary" ] (
          lib.hm.generators.mkImpureConfigCleanup {
            file = config.home.file.".vibe/config.toml";
          }
        )
      );

      file.".vibe/config.toml" = lib.mkIf (!cfg.mutableSettings) {
        source = generatedSettings;
      };
    };
  };
}
