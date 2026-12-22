{
  config,
  lib,
  pkgs,
  ...
}:
let

  cfg = config.programs.mistral-vibe;

  settingsFormat = pkgs.formats.toml { };

  normalizeSkillsDirectory =
    source:
    if lib.isPath source then
      source
    else
      pkgs.runCommandLocal "mistral-vibe-skills" { } ''
        if [[ ! -d ${lib.escapeShellArg (toString source)} ]]; then
          echo ${lib.escapeShellArg "programs.mistral-vibe.skills must be a directory"} >&2
          exit 1
        fi
        ln -s ${lib.escapeShellArg (toString source)} "$out"
      '';

  normalizeSkill =
    source:
    pkgs.runCommandLocal "mistral-vibe-skill" { } ''
      source=${lib.escapeShellArg (toString source)}
      if [[ -d "$source" ]]; then
        ln -s "$source" "$out"
      elif [[ -f "$source" ]]; then
        mkdir "$out"
        ln -s "$source" "$out/SKILL.md"
      else
        echo "Mistral Vibe skill source must be a file or directory: $source" >&2
        exit 1
      fi
    '';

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
        Whether to merge [](#opt-programs.mistral-vibe.settings) into a writable
        {file}`~/.vibe/config.toml` during activation instead of linking it from
        the Nix store, preserving settings added by Vibe or the user.

        When enabled, declared values take precedence over existing values,
        keys later removed from [](#opt-programs.mistral-vibe.settings) stay in
        the file, and comments and formatting are not preserved. Turning the
        option off links the file again; an unmodified merged file is replaced
        automatically, while other files use the normal collision and backup
        handling. When settings are empty, the file is left unmanaged.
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
      type = lib.types.either (lib.types.attrsOf (
        lib.types.oneOf [
          lib.types.lines
          lib.types.path
          lib.types.str
        ]
      )) lib.types.path;
      default = { };
      example = lib.literalExpression ''
        {
          git-release = '''
            ---
            name: git-release
            description: Create consistent releases and changelogs
            ---

            ## What I do

            - Draft release notes from merged PRs
            - Propose a version bump
          ''';

          data-analysis = ./skills/data-analysis;
        }
      '';
      description = ''
        Custom skills for Mistral Vibe.

        This option can be either:
        - An attribute set defining skills
        - A path to a directory containing skill folders

        If an attribute set is used, the attribute name becomes the skill
        directory name, and the value is either:
        - Inline content as a string (creates {file}`~/.vibe/skills/<name>/SKILL.md`)
        - A path to a file (creates {file}`~/.vibe/skills/<name>/SKILL.md`)
        - A path to a directory (symlinks {file}`~/.vibe/skills/<name>/` to that directory)

        If a path is used, it is expected to contain one folder per skill name,
        each containing a {file}`SKILL.md`. The directory is symlinked to
        {file}`~/.vibe/skills/`.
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
      assertions = [
        {
          assertion = !lib.isPath cfg.skills || lib.pathIsDirectory cfg.skills;
          message = "`programs.mistral-vibe.skills` must be a directory when set to a path";
        }
      ];

      home.packages = lib.mkIf (cfg.package != null) [ cfg.package ];

      home.file =
        lib.optionalAttrs (!cfg.mutableSettings && cfg.settings != { }) {
          ".vibe/config.toml".source = settingsSource;
        }
        // {
          ".vibe/AGENTS.md" =
            if lib.hm.strings.isPathLike cfg.context then
              { source = cfg.context; }
            else
              lib.mkIf (cfg.context != "") { text = cfg.context; };
        }
        // lib.optionalAttrs (lib.hm.strings.isPathLike cfg.skills) {
          ".vibe/skills" = {
            source = normalizeSkillsDirectory cfg.skills;
            recursive = true;
          };
        }
        // lib.optionalAttrs (lib.isAttrs cfg.skills) (
          lib.mapAttrs' (
            name: content:
            if lib.isPath content && lib.pathIsDirectory content then
              lib.nameValuePair ".vibe/skills/${name}" {
                source = content;
                recursive = true;
              }
            else if lib.hm.strings.isPathLike content && !lib.isPath content then
              lib.nameValuePair ".vibe/skills/${name}" {
                source = normalizeSkill content;
                recursive = true;
              }
            else
              lib.nameValuePair ".vibe/skills/${name}/SKILL.md" (
                if lib.hm.strings.isPathLike content then { source = content; } else { text = content; }
              )
          ) cfg.skills
        );

      home.activation.mistralVibeMutableSettings =
        lib.mkIf (cfg.mutableSettings && cfg.settings != { }) (
          lib.hm.dag.entryAfter [ "linkGeneration" ] mutableSettingsActivation
        );

      # Turning mutableSettings off links config.toml again; remove an
      # unchanged merged copy first so the link can replace it.
      home.activation.mistralVibeImmutableSettings =
        let
          cleanup = lib.hm.generators.mkImpureConfigCleanup {
            file = config.home.file.".vibe/config.toml";
          };
        in
        lib.mkIf (!cfg.mutableSettings && cfg.settings != { } && cleanup != "") (
          lib.hm.dag.entryBetween [ "linkGeneration" ] [ "writeBoundary" ] cleanup
        );
    }
  );
}
