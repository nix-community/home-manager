{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    literalExpression
    mkIf
    mkOption
    types
    ;

  cfg = config.programs.starship;

  tomlFormat = pkgs.formats.toml { };
  hasGeneratedConfig = cfg.settings != { } || cfg.presets != [ ];

  effectivePackage =
    if cfg.extraPackages != [ ] then
      pkgs.symlinkJoin {
        name = "${lib.getName cfg.package}-wrapped-${lib.getVersion cfg.package}";
        paths = [ cfg.package ];
        preferLocalBuild = true;
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          wrapProgram $out/bin/starship \
            --suffix PATH : ${lib.makeBinPath cfg.extraPackages}
        '';
      }
    else
      cfg.package;

  # Templates come from the configured package's patched source. Render them
  # here so runtime calls retain the extraPackages wrapper.
  hasShellIntegration = cfg.package ? shellIntegration;
  shellIntegration = pkgs.runCommand "starship-shell-integration" { } ''
    mkdir -p "$out"
    for shell in bash zsh fish nu; do
      substitute "${cfg.package.shellIntegration}/starship.$shell.in" \
        "$out/starship.$shell" \
        --replace-fail '::STARSHIP::' '${effectivePackage}/bin/starship'
    done
  '';

  initFish = if cfg.enableInteractive then "interactiveShellInit" else "shellInitLast";
in
{
  meta.maintainers = [ lib.maintainers.kallisti-dev ];

  options.programs.starship = {
    enable = lib.mkEnableOption "starship";

    package = lib.mkPackageOption pkgs "starship" { };

    extraPackages = mkOption {
      type = with types; listOf package;
      default = [ ];
      example = literalExpression "[ pkgs.jj-starship ]";
      description = "Extra packages available to starship.";
    };

    settings = mkOption {
      inherit (tomlFormat) type;
      default = { };
      example = lib.literalExpression ''
        {
          add_newline = false;
          format = lib.concatStrings [
            "$line_break"
            "$package"
            "$line_break"
            "$character"
          ];
          scan_timeout = 10;
          character = {
            success_symbol = "➜";
            error_symbol = "➜";
          };
        }
      '';
      description = ''
        Configuration written to
        {file}`$XDG_CONFIG_HOME/starship.toml`.

        See <https://starship.rs/config/> for the full list
        of options.
      '';
    };

    presets = mkOption {
      type = with types; listOf (either str path);
      default = [ ];
      example = literalExpression ''
        [
          "nerd-font-symbols"
          ./custom-preset.toml
        ]
      '';
      description = ''
        Preset files to be merged with settings in order.

        Each entry can be either the name of a built-in Starship preset or a
        path to a TOML file.

        See <https://starship.rs/presets/> for the full list of available built-in presets.
      '';
    };

    enableBashIntegration = lib.hm.shell.mkBashIntegrationOption { inherit config; };

    enableFishIntegration = lib.hm.shell.mkFishIntegrationOption { inherit config; };

    enableIonIntegration = lib.hm.shell.mkIonIntegrationOption { inherit config; };

    enableNushellIntegration = lib.hm.shell.mkNushellIntegrationOption { inherit config; };

    enableZshIntegration = lib.hm.shell.mkZshIntegrationOption { inherit config; };

    enableInteractive = mkOption {
      type = types.bool;
      default = true;
      description = ''
        Only enable starship when the shell is interactive. This option is only
        valid for the Fish shell.

        Some plugins require this to be set to `false` to function correctly.
      '';
    };

    enableTransience = mkOption {
      type = types.bool;
      default = false;
      description = ''
        The TransientPrompt feature of Starship replaces previous prompts with a
        custom string. This is only a valid option for the Fish shell.

        For documentation on how to change the default replacement string and
        for more information visit
        https://starship.rs/advanced-config/#transientprompt-and-transientrightprompt-in-cmd
      '';
    };

    configPath = mkOption {
      type = lib.types.str;
      default = "${config.xdg.configHome}/starship.toml";
      defaultText = lib.literalExpression "\${config.xdg.configHome}/starship.toml";
      description = ''
        Relative path to the user's home directory where the Starship config should be stored.
      '';
    };

    validateFiles = mkOption {
      type = types.submodule {
        options = {
          config = lib.mkEnableOption ''
            the validation of the generated configuration file
            ({file}`$XDG_CONFIG_HOME/starship.toml`) against the corresponding
            JSON schema of the configured package using {command}`check-jsonschema`.
          '';
        };
      };
      default = { };
      description = ''
        Whether to validate the generated configuration files against the
        corresponding JSON schemas of the configured package
        ({option}`programs.starship.package`) using {command}`check-jsonschema`.
      '';
    };
  };

  config = mkIf cfg.enable {
    home = {
      packages = [ effectivePackage ];

      sessionVariables.STARSHIP_CONFIG = cfg.configPath;

      file.${cfg.configPath} = mkIf hasGeneratedConfig (
        let
          schema = if cfg.validateFiles.config then cfg.package.passthru.jsonschema.config else null;
          orderedTomlFormat = lib.hm.generators.mkDAGOrderedTomlFormat {
            inherit pkgs tomlFormat schema;
          };
          settingsFile = orderedTomlFormat.generate "starship-config" cfg.settings;
          presetFile =
            f:
            if lib.hm.strings.isPathLike f then "${f}" else "${cfg.package}/share/starship/presets/${f}.toml";
        in
        if cfg.presets == [ ] then
          {
            source = settingsFile;
          }
        else
          {
            source =
              pkgs.runCommand "starship.toml"
                {
                  nativeBuildInputs = [
                    pkgs.yq
                  ]
                  ++ (lib.optional (schema != null) pkgs.check-jsonschema);
                }
                (
                  ''
                    tomlq -s -t 'reduce .[] as $item ({}; . * $item)' \
                      ${lib.escapeShellArgs (map presetFile cfg.presets)} \
                      ${lib.escapeShellArg "${settingsFile}"} \
                      > $out
                  ''
                  + (lib.optionalString (schema != null) ''
                    check-jsonschema \
                      --force-filetype=toml \
                      --schemafile=${lib.escapeShellArg "${schema}"} \
                      "$out"
                  '')
                );
          }
      );

    };

    programs = {
      bash.initExtra = mkIf cfg.enableBashIntegration (
        lib.mkOrder 1900 ''
          if [[ "$TERM" != "dumb" && "$TERM" != "linux" ]]; then
            ${
              if hasShellIntegration then
                "source ${shellIntegration}/starship.bash"
              else
                ''eval "$(${lib.getExe cfg.package} init bash --print-full-init)"''
            }
          fi
        ''
      );

      zsh.initContent = mkIf cfg.enableZshIntegration ''
        if [[ "$TERM" != "dumb" && "$TERM" != "linux" ]]; then
          ${
            if hasShellIntegration then
              "source ${shellIntegration}/starship.zsh"
            else
              ''eval "$(${lib.getExe cfg.package} init zsh)"''
          }
        fi
      '';

      fish.${initFish} = mkIf cfg.enableFishIntegration ''
        if test "$TERM" != "dumb" -a "$TERM" != "linux"
          ${
            if hasShellIntegration then
              "source ${shellIntegration}/starship.fish"
            else
              "${lib.getExe cfg.package} init fish | source"
          }
          ${lib.optionalString cfg.enableTransience "enable_transience"}
        end
      '';

      ion.initExtra = mkIf cfg.enableIonIntegration ''
        if test "$TERM" != "dumb" && test "$TERM" != "linux"
          eval $(${lib.getExe cfg.package} init ion)
        end
      '';

      nushell = mkIf cfg.enableNushellIntegration {
        extraConfig =
          if hasShellIntegration then
            ''
              if $env.TERM? != "dumb" and $env.TERM? != "linux" {
                use ${shellIntegration}/starship.nu
              }
            ''
          else
            ''
              mkdir ($nu.data-dir | path join "vendor/autoload")
              ${lib.getExe cfg.package} init nu | save -f ($nu.data-dir | path join "vendor/autoload/starship.nu")
            '';
      };
    };
  };
}
