{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.omnidiff;

  inherit (lib)
    elem
    getExe
    mkDefault
    mkEnableOption
    mkIf
    mkMerge
    mkOption
    mkPackageOption
    types
    ;
in
{
  meta.maintainers = with lib.maintainers; [ gs-101 ];

  options.programs.omnidiff = {
    enable = mkEnableOption "omnidiff, a diff tool capable of handling formats other than text";

    package = mkPackageOption pkgs "omnidiff" { };

    git = {
      enable = mkOption {
        type = types.bool;
        default = false;
        description = ''
          Whether to enable git integration for omnidiff.

          When enabled, omnidiff will be configured as a git difftool, as
          git's external diff command, or both, depending on the value of
          {option}`programs.omnidiff.git.mode`.

          Requires {option}`programs.git.enable` to be enabled.
        '';
      };

      mode = mkOption {
        type = types.enum [
          "difftool"
          "external"
          "both"
        ];
        default = "difftool";
        example = "both";
        description = ''
          How omnidiff integrates with git.

          - `"difftool"`: only configure omnidiff as a git difftool
            (`diff.tool`, `difftool.prompt`, and `difftool.omnidiff.cmd`),
            leaving {command}`git diff` untouched.
          - `"external"`: set `diff.external` so {command}`git diff` uses
            omnidiff in non-interactive text mode. For commit history, use
            {command}`git log -p --ext-diff`.
          - `"both"`: configure both the difftool and `diff.external`.
        '';
      };
    };

    jujutsu = {
      enable = mkOption {
        type = types.bool;
        default = false;
        description = ''
          Whether to enable jujutsu integration for omnidiff.

          When enabled, omnidiff will be registered as a jujutsu diff tool
          and configured as the default `ui.diff-formatter`.

          Requires {option}`programs.jujutsu.enable` to be enabled.
        '';
      };
    };
  };

  config = mkMerge [
    (mkIf cfg.enable {
      assertions = [
        {
          assertion = cfg.git.enable -> config.programs.git.enable;
          message = "programs.omnidiff.git.enable requires programs.git.enable.";
        }
        {
          assertion = cfg.jujutsu.enable -> config.programs.jujutsu.enable;
          message = "programs.omnidiff.jujutsu.enable requires programs.jujutsu.enable.";
        }
      ];
      home.packages = [ cfg.package ];
    })

    (mkIf (cfg.enable && cfg.git.enable) {
      programs.git.iniContent =
        let
          omnidiffExe = getExe cfg.package;
        in
        mkMerge [
          (mkIf
            (elem cfg.git.mode [
              "difftool"
              "both"
            ])
            {
              diff.tool = mkDefault "omnidiff";
              difftool = {
                prompt = mkDefault false;
                omnidiff.cmd = ''${omnidiffExe} -- "$LOCAL" "$REMOTE"'';
              };
            }
          )
          (mkIf
            (elem cfg.git.mode [
              "external"
              "both"
            ])
            {
              diff.external = omnidiffExe;
            }
          )
        ];
    })

    (mkIf (cfg.enable && cfg.jujutsu.enable) {
      programs.jujutsu.settings = {
        merge-tools.omnidiff = {
          program = getExe cfg.package;
          diff-args = [
            "--"
            "$left"
            "$right"
          ];
          diff-invocation-mode = "file-by-file";
        };
        ui.diff-formatter = mkDefault "omnidiff";
      };
    })
  ];
}
