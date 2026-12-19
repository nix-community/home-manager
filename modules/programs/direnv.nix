{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    mkOption
    mkRemovedOptionModule
    mkEnableOption
    types
    mkPackageOption
    mkIf
    mkAfter
    getExe
    ;

  cfg = config.programs.direnv;

  tomlFormat = pkgs.formats.toml { };

in
{
  meta.maintainers = with lib.maintainers; [
    khaneliman
    rycee
    shikanime
  ];

  imports = [
    (lib.mkRemovedOptionModule [
      "programs"
      "direnv"
      "enableNixDirenvIntegration"
    ] "Use `programs.direnv.nix-direnv.enable` instead.")
    (mkRemovedOptionModule [
      "programs"
      "direnv"
      "nix-direnv"
      "enableFlakes"
    ] "Flake support is now always enabled.")
  ];

  options.programs.direnv = {
    enable = mkEnableOption "direnv, the environment switcher";

    package = mkPackageOption pkgs "direnv" { };

    config = mkOption {
      inherit (tomlFormat) type;
      default = { };
      description = ''
        Configuration written to
        {file}`$XDG_CONFIG_HOME/direnv/direnv.toml`.

        See
        {manpage}`direnv.toml(1)`.
        for the full list of options.
      '';
    };

    stdlib = mkOption {
      type = types.lines;
      default = "";
      description = ''
        Custom stdlib written to
        {file}`$XDG_CONFIG_HOME/direnv/direnvrc`.
      '';
    };

    enableBashIntegration = lib.hm.shell.mkBashIntegrationOption { inherit config; };

    enableFishIntegration = lib.hm.shell.mkFishIntegrationOption { inherit config; };

    enableGitIntegration = mkEnableOption "Git integration" // {
      description = ''
        Whether to configure Git to globally ignore {file}`.direnv/`.
      '';
    };

    enableNushellIntegration = lib.hm.shell.mkNushellIntegrationOption { inherit config; };

    enableZshIntegration = lib.hm.shell.mkZshIntegrationOption { inherit config; };

    nix-direnv = {
      enable =
        mkEnableOption ''
          [nix-direnv](https://github.com/nix-community/nix-direnv),
          a fast, persistent use_nix implementation for direnv''
        // {
          default = true;
          example = false;
        };

      package = mkPackageOption pkgs "nix-direnv" { };
    };

    mise = {
      enable = mkEnableOption ''
        [mise](https://mise.jdx.dev/direnv.html),
        integration of use_mise for direnv'';

      package = mkPackageOption pkgs "mise" { nullable = true; };
    };

    silent = mkEnableOption "silent mode, that is, disabling direnv logging";
  };

  config =
    let
      packageVersion = lib.getVersion cfg.package;
      isVersion236orHigher = lib.versionAtLeast packageVersion "2.36.0";

      zshEval = ''eval "$(${getExe cfg.package} hook zsh)"'';

      prebuildZshHook = pkgs.stdenv.buildPlatform.canExecute pkgs.stdenv.hostPlatform;

      zshHook = pkgs.runCommand "direnv-hook.zsh" { } ''
        ${getExe cfg.package} hook zsh > "$out"
      '';
    in
    mkIf cfg.enable {
      home.packages = [ cfg.package ];

      programs = {
        direnv.config = {
          global = mkIf (cfg.silent && isVersion236orHigher) {
            log_format = "-";
            log_filter = "^$";
          };
        };

        git.ignores = mkIf cfg.enableGitIntegration [
          ".direnv/"
        ];

        bash.initExtra = mkIf cfg.enableBashIntegration (
          # Using `mkAfter` to make it more likely to appear after other
          # manipulations of the prompt.
          mkAfter ''
            eval "$(${getExe cfg.package} hook bash)"
          ''
        );

        fish.interactiveShellInit = mkIf cfg.enableFishIntegration (
          # Using `mkAfter` to make it more likely to appear after other
          # manipulations of the prompt.
          mkAfter ''
            if not functions -q __direnv_export_eval
              ${getExe cfg.package} hook fish | source
            end
          ''
        );

        zsh.initContent = mkIf cfg.enableZshIntegration (
          if prebuildZshHook then
            ''
              # `direnv hook` writes this path into the script it prints.
              if [[ -n ''${DIRENV_EXE_PATH-} ]]; then
                ${zshEval}
              else
                source ${zshHook}
              fi
            ''
          else
            ''
              ${zshEval}
            ''
        );

        # Using `mkAfter` to make it more likely to appear after other
        # manipulations of the prompt.
        nushell.extraConfig = mkIf cfg.enableNushellIntegration (mkAfter ''
          $env.config = ($env.config? | default {})
          $env.config.hooks = ($env.config.hooks? | default {})
          $env.config.hooks.pre_prompt = (
              $env.config.hooks.pre_prompt?
              | default []
              | append {||
                  let direnv = (
                      ${getExe cfg.package} export json e> /dev/stderr
                      | complete
                      | get stdout
                      | from json --strict
                      | default {}
                  )

                  for key in ($direnv | columns) {
                      if ($direnv | get $key) == null {
                          hide-env --ignore-errors $key
                      }
                  }

                  $direnv
                  | items {|key, value|
                      let value = do (
                          {
                            "PATH": {
                              from_string: {|s| $s | split row (char esep) | path expand --no-symlink }
                              to_string: {|v| $v | path expand --no-symlink | str join (char esep) }
                            }
                          }
                          | merge ($env.ENV_CONVERSIONS? | default {})
                          | get ([[value, optional, insensitive]; [$key, true, true] [from_string, true, false]] | into cell-path)
                          | if ($in | is-empty) { {|x| $x} } else { $in }
                      ) $value
                      return [ $key $value ]
                  }
                  | where {|pair| $pair.1 != null }
                  | into record
                  | load-env
              }
          )
        '');
      };

      xdg.configFile = {
        "direnv/direnv.toml" = mkIf (cfg.config != { }) {
          source = tomlFormat.generate "direnv-config" cfg.config;
        };

        "direnv/lib/hm-nix-direnv.sh" = mkIf cfg.nix-direnv.enable {
          source = "${cfg.nix-direnv.package}/share/nix-direnv/direnvrc";
        };

        "direnv/direnvrc" = lib.mkIf (cfg.stdlib != "") { text = cfg.stdlib; };

        "direnv/lib/hm-mise.sh" = mkIf cfg.mise.enable {
          text = ''
            eval "$(${if cfg.mise.package != null then getExe cfg.mise.package else "mise"} direnv activate)"
          '';
        };
      };

      home.sessionVariables = lib.mkIf (cfg.silent && !isVersion236orHigher) { DIRENV_LOG_FORMAT = ""; };
    };
}
