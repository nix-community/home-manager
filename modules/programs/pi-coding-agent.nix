{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    literalExpression
    mkEnableOption
    mkIf
    mkOption
    mkPackageOption
    ;

  cfg = config.programs.pi-coding-agent;

  jsonFormat = pkgs.formats.json { };

  upstreamConfigDir = "${config.home.homeDirectory}/.pi/agent";

  skillsDir = "${cfg.configDir}/skills";
  skillsArePath = lib.hm.strings.isPathLike cfg.skills;
  skillsNeedNormalization = skillsArePath && !lib.isPath cfg.skills;

  skillSources =
    if !skillsArePath && builtins.isAttrs cfg.skills then
      cfg.skills
    else if lib.isPath cfg.skills && lib.pathIsDirectory cfg.skills then
      lib.mapAttrs (name: _type: cfg.skills + "/${name}") (builtins.readDir cfg.skills)
    else
      { };

  mkSkillEntry =
    name: content:
    if lib.isPath content && lib.pathIsDirectory content then
      lib.nameValuePair "${skillsDir}/${name}" {
        source = content;
        recursive = true;
      }
    else if lib.isPath content then
      lib.nameValuePair "${skillsDir}/${name}/SKILL.md" { source = content; }
    else if lib.hm.strings.isPathLike content then
      lib.nameValuePair "${skillsDir}/${name}" {
        source =
          pkgs.runCommandLocal "pi-coding-agent-skill-${lib.strings.sanitizeDerivationName name}" { }
            ''
              source=${lib.escapeShellArg "${content}"}
              if [[ -d "$source" ]]; then
                ln -s "$source" "$out"
              elif [[ -f "$source" ]]; then
                mkdir -p "$out"
                ln -s "$source" "$out/SKILL.md"
              else
                echo "Pi skill source '$source' is neither a file nor a directory" >&2
                exit 1
              fi
            '';
        recursive = true;
      }
    else
      lib.nameValuePair "${skillsDir}/${name}/SKILL.md" { text = content; };

  normalizedSkills = pkgs.runCommandLocal "pi-coding-agent-skills" { } ''
    source=${lib.escapeShellArg "${cfg.skills}"}
    if [[ ! -d "$source" ]]; then
      echo "programs.pi-coding-agent.skills must be a directory when set to a path" >&2
      exit 1
    fi

    mkdir -p "$out/stage" "$out/normalized"
    shopt -s dotglob nullglob
    for skill in "$source"/*; do
      name="''${skill##*/}"
      if [[ -d "$skill" ]]; then
        ln -s "$skill" "$out/stage/$name"
      elif [[ -f "$skill" ]]; then
        mkdir -p "$out/normalized/$name"
        cp "$skill" "$out/normalized/$name/SKILL.md"
        ln -s "$out/normalized/$name" "$out/stage/$name"
      else
        echo "Pi skill source '$skill' is neither a file nor a directory" >&2
        exit 1
      fi
    done
  '';

  packageWithExtraPackages =
    if cfg.package != null && cfg.extraPackages != [ ] then
      pkgs.symlinkJoin {
        inherit (cfg.package) meta;
        name = "${lib.getName cfg.package}-wrapped-${lib.getVersion cfg.package}";
        paths = [ cfg.package ];
        preferLocalBuild = true;
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          wrapProgram $out/bin/pi \
            --suffix PATH : ${lib.makeBinPath cfg.extraPackages}
        '';
      }
    else
      cfg.package;
in
{
  meta.maintainers = with lib.maintainers; [ semi710 ];

  options.programs.pi-coding-agent = {
    enable = mkEnableOption "pi-coding-agent";

    package = mkPackageOption pkgs "pi-coding-agent" { nullable = true; };

    extraPackages = mkOption {
      type = with lib.types; listOf package;
      default = [ ];
      example = literalExpression "[ pkgs.nodejs pkgs.bun ]";
      description = ''
        Extra packages available to Pi Coding Agent.
        These are added to the PATH of the wrapped pi binary.

        Needed for packages installed by pi (e.g.
        {command}`npm:@termdraw/pi` requires {command}`npm` and
        {command}`bun`).
      '';
    };

    configDir = mkOption {
      type = lib.types.str;
      default = upstreamConfigDir;
      defaultText = literalExpression ''"''${config.home.homeDirectory}/.pi/agent"'';
      example = literalExpression ''"''${config.xdg.configHome}/pi/agent"'';
      description = ''
        Directory holding Pi Coding Agent's configuration files.

        Defaults to {file}`~/.pi/agent`, matching the upstream
        {command}`pi` CLI default. The {env}`PI_CODING_AGENT_DIR`
        environment variable is exported automatically whenever the
        directory differs from this default so the CLI reads
        configuration from the same location.
      '';
    };

    mutableSettings = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Keep settings.json writable. Packages are matched by npm name or Git
        repository, ignoring versions and refs. Declared entries replace matching
        entries in place; other entries keep their relative order. Local paths
        are resolved lexically against the configuration directory, without following
        symlinks. Home-relative paths and local file URLs are also supported.
        Unsupported Git source forms cause activation to fail rather than leave
        a stale pin. The enabledModels list is replaced as a whole when declared.
        Other configuration files remain immutable.

        Declared values take precedence on activation. Removing a declaration does
        not remove it from the existing file. Stop the application before activation
        to avoid concurrent writes. Comments and formatting are not preserved.
        Switching back to immutable configuration uses Home Manager's normal
        file collision handling.
      '';
    };

    settings = mkOption {
      inherit (jsonFormat) type;
      default = { };
      example = {
        defaultProvider = "anthropic";
        defaultModel = "claude-sonnet-4-20250514";
        defaultThinkingLevel = "medium";
        theme = "dark";
        packages = [
          "npm:@termdraw/pi"
          "npm:pi-mcp-adapter"
        ];
        compaction = {
          enabled = true;
          reserveTokens = 16384;
          keepRecentTokens = 20000;
        };
        retry = {
          enabled = true;
          maxRetries = 3;
        };
        enabledModels = [
          "claude-*"
          "gpt-4o"
        ];
      };
      description = ''
        Configuration written to
        {file}`~/.pi/agent/settings.json`.
        See <https://pi.dev/docs/latest/settings> for the
        documentation.
      '';
    };

    keybindings = mkOption {
      inherit (jsonFormat) type;
      default = { };
      example = {
        "tui.editor.cursorUp" = [
          "up"
          "ctrl+p"
        ];
        "tui.editor.cursorDown" = [
          "down"
          "ctrl+n"
        ];
        "tui.editor.deleteWordBackward" = [
          "ctrl+w"
          "alt+backspace"
        ];
      };
      description = ''
        Keybindings configuration written to
        {file}`~/.pi/agent/keybindings.json`.
        See <https://pi.dev/docs/latest/keybindings> for the
        documentation.
      '';
    };

    models = mkOption {
      inherit (jsonFormat) type;
      default = { };
      example = {
        providers = {
          ollama = {
            baseUrl = "http://localhost:11434/v1";
            api = "openai-completions";
            apiKey = "ollama";
            models = [ { id = "llama3.1:8b"; } ];
          };
        };
      };
      description = ''
        Custom model providers written to
        {file}`~/.pi/agent/models.json`.

        Each provider entry may contain `baseUrl`,
        `api`, `apiKey`, `compat`, and a `models`
        list with `id`, `name`, `reasoning`, etc.

        See <https://pi.dev/docs/latest/models> for the
        documentation.
      '';
    };

    context = mkOption {
      type = lib.types.either lib.types.lines lib.types.path;
      default = "";
      description = ''
        Global context for Pi Coding Agent.

        The value is either:
        - Inline content as a string
        - A path to a file containing the content

        The configured content is written to
        {file}`AGENTS.md` inside
        {option}`programs.pi-coding-agent.configDir`
        (default {file}`~/.pi/agent/AGENTS.md`).
      '';
      example = literalExpression "./pi-context.md";
    };

    appendSystem = mkOption {
      type = lib.types.either lib.types.lines lib.types.path;
      default = "";
      description = ''
        Additional instructions appended to Pi Coding Agent's system prompt.

        The value is either:
        - Inline content as a string
        - A path to a file containing the content

        The configured content is written to
        {file}`APPEND_SYSTEM.md` inside
        {option}`programs.pi-coding-agent.configDir`
        (default {file}`~/.pi/agent/APPEND_SYSTEM.md`).

        A project-local {file}`.pi/APPEND_SYSTEM.md` takes precedence
        over this file.
      '';
      example = literalExpression "./pi-append-system.md";
    };

    skills = mkOption {
      type = with lib.types; either (attrsOf (either lines path)) path;
      default = { };
      description = ''
        Custom skills for Pi Coding Agent.

        This option can be either:
        - An attribute set defining skills
        - A path to a directory containing skill folders

        If an attribute set is used, the attribute name becomes the
        skill directory name, and the value is either:
        - Inline content as a string (creates {file}`skills/<name>/SKILL.md`)
        - A path to a file (creates {file}`skills/<name>/SKILL.md`)
        - A path to a directory (creates {file}`skills/<name>/` with all files)

        This also accepts Nix store paths, for example a skill directory
        from a package.

        If a path is used, it is expected to contain one folder per
        skill name, each containing a {file}`SKILL.md`. The directory is
        symlinked into the {file}`skills/` subdirectory of
        {option}`programs.pi-coding-agent.configDir`.
      '';
      example = literalExpression ''
        {
          xlsx = ./skills/xlsx/SKILL.md;
          data-analysis = ./skills/data-analysis;
          pdf-processing = '''
            ---
            name: pdf-processing
            description: Extract text and tables from PDF files, fill forms, merge documents. Use when working with PDF files or when the user mentions PDFs, forms, or document extraction.
            ---

            # PDF Processing

            ## Quick start

            Use pdfplumber to extract text from PDFs:

            ```python
            import pdfplumber

            with pdfplumber.open("document.pdf") as pdf:
                text = pdf.pages[0].extract_text()
            ```
          ''';

          # A skill can also be a subdirectory within a package source (store path)
          beads = "''${pkgs.beads.src}/claude-plugin/skills/beads";
        }
      '';
    };

  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = !lib.isPath cfg.skills || lib.pathIsDirectory cfg.skills;
        message = "`programs.pi-coding-agent.skills` must be a directory when set to a path";
      }
    ];

    home = {
      activation.piCodingAgentMutableSettings = lib.mkIf (cfg.mutableSettings && cfg.settings != { }) (
        lib.hm.dag.entryAfter [ "linkGeneration" ] (
          lib.hm.generators.mkImpureConfigMerger {
            inherit pkgs;
            format = "json";
            empty = "{}";
            mode = "600";
            path = "${cfg.configDir}/settings.json";
            staticSettings = jsonFormat.generate "pi-coding-agent-settings.json" cfg.settings;

            jqOperation = ''
              ${builtins.toJSON config.home.homeDirectory} as $homeDirectory
              | ${builtins.toJSON cfg.configDir} as $configDir
              | ${builtins.readFile ./pi-coding-agent-settings-filter.jq}
            '';
          }
        )
      );

      packages = mkIf (packageWithExtraPackages != null) [
        packageWithExtraPackages
      ];

      sessionVariables = lib.mkIf (cfg.configDir != upstreamConfigDir) {
        PI_CODING_AGENT_DIR = cfg.configDir;
      };

      file = lib.mkMerge [
        (mkIf (!cfg.mutableSettings && cfg.settings != { }) {
          "${cfg.configDir}/settings.json".source =
            jsonFormat.generate "pi-coding-agent-settings.json" cfg.settings;
        })

        (mkIf (cfg.keybindings != { }) {
          "${cfg.configDir}/keybindings.json".source =
            jsonFormat.generate "pi-coding-agent-keybindings.json" cfg.keybindings;
        })

        (mkIf (cfg.models != { }) {
          "${cfg.configDir}/models.json".source =
            jsonFormat.generate "pi-coding-agent-models.json" cfg.models;
        })

        (
          if lib.hm.strings.isPathLike cfg.context then
            { "${cfg.configDir}/AGENTS.md".source = cfg.context; }
          else
            (mkIf (cfg.context != "") {
              "${cfg.configDir}/AGENTS.md".text = cfg.context;
            })
        )

        (
          if lib.hm.strings.isPathLike cfg.appendSystem then
            { "${cfg.configDir}/APPEND_SYSTEM.md".source = cfg.appendSystem; }
          else
            (mkIf (cfg.appendSystem != "") {
              "${cfg.configDir}/APPEND_SYSTEM.md".text = cfg.appendSystem;
            })
        )

        (lib.mapAttrs' mkSkillEntry skillSources)

        (mkIf skillsNeedNormalization {
          "${skillsDir}" = {
            source = normalizedSkills + "/stage";
            recursive = true;
            ignorelinks = true;
          };
        })
      ];
    };
  };

}
