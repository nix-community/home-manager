{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.zoxide;

  cfgOptions = lib.concatStringsSep " " cfg.options;

  zshEval = ''eval "$(${lib.getExe cfg.package} init zsh ${cfgOptions})"'';

  # The options are shell text that zsh expands at startup, so only the
  # default invocation is run in the builder.
  prebuildZshInit =
    cfg.options == [ ] && pkgs.stdenv.buildPlatform.canExecute pkgs.stdenv.hostPlatform;

  zshInit = pkgs.runCommand "zoxide-init.zsh" { } ''
    ${lib.getExe cfg.package} init zsh > "$out"
  '';
in
{
  meta.maintainers = [ ];

  options.programs.zoxide = {
    enable = lib.mkEnableOption "zoxide";

    package = lib.mkPackageOption pkgs "zoxide" { };

    options = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "--no-cmd" ];
      description = ''
        List of options to pass to zoxide init.
      '';
    };

    enableBashIntegration = lib.hm.shell.mkBashIntegrationOption { inherit config; };

    enableFishIntegration = lib.hm.shell.mkFishIntegrationOption { inherit config; };

    enableNushellIntegration = lib.hm.shell.mkNushellIntegrationOption { inherit config; };

    enableZshIntegration = lib.hm.shell.mkZshIntegrationOption { inherit config; };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ];

    programs.bash.initExtra = lib.mkIf cfg.enableBashIntegration (
      lib.mkOrder 2000 ''
        eval "$(${lib.getExe cfg.package} init bash ${cfgOptions})"
      ''
    );

    programs.zsh.initContent = lib.mkIf cfg.enableZshIntegration (
      # After `compInit` in `zsh`
      lib.mkOrder 851 (
        if prebuildZshInit then
          ''
            # `zoxide init` writes these variables into the script it prints.
            if [[ ''${_ZO_ECHO-} == 1 || ''${_ZO_RESOLVE_SYMLINKS-} == 1 ]]; then
              ${zshEval}
            else
              source ${zshInit}
            fi
          ''
        else
          ''
            ${zshEval}
          ''
      )
    );

    programs.fish.interactiveShellInit = lib.mkIf cfg.enableFishIntegration ''
      ${lib.getExe cfg.package} init fish ${cfgOptions} | source
    '';

    programs.nushell = lib.mkIf cfg.enableNushellIntegration {
      extraConfig = ''
        source ${
          pkgs.runCommand "zoxide-nushell-config.nu" { } ''
            ${lib.getExe cfg.package} init nushell ${cfgOptions} >> "$out"
          ''
        }
      '';
    };
  };
}
