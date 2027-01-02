{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib)
    isPath
    listToAttrs
    makeBinPath
    mapAttrs'
    nameValuePair
    optional
    optionals
    ;

  cfg = config.programs.presenterm;

  yamlFormat = pkgs.formats.yaml { };

  runtimeInputs =
    optionals cfg.render.latex.enable [
      pkgs.typst
      pkgs.pandoc
    ]
    ++ optional cfg.render.mermaid.enable pkgs.mermaid-cli
    ++ optional cfg.exportPdf.enable pkgs.python3Packages.weasyprint;

  finalPackage =
    if runtimeInputs == [ ] then
      cfg.package
    else
      pkgs.symlinkJoin {
        name = "${cfg.package.name}-wrapped";
        paths = [ cfg.package ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          wrapProgram $out/bin/presenterm \
            --prefix PATH : ${makeBinPath runtimeInputs}
        '';
      };
in
{
  meta.maintainers = with lib.maintainers; [ o_abreu ];

  options.programs.presenterm =
    let
      themeType = lib.types.either lib.types.path yamlFormat.type;
    in
    {
      enable = lib.mkEnableOption "presenterm, a terminal-based presentation tool";

      package = lib.mkPackageOption pkgs "presenterm" { };

      settings = lib.mkOption {
        type = yamlFormat.type;
        default = { };
        example = lib.literalExpression ''
          {
            defaults = {
              theme = "dark";
              image_protocol = "kitty-local";
            };
            options = {
              implicit_slide_ends = false;
              incremental_lists = false;
            };
          }
        '';
        description = ''
          Configuration written to
          {file}`$XDG_CONFIG_HOME/presenterm/config.yaml`.
          See <https://github.com/mfontanini/presenterm/blob/master/config.sample.yaml>
          for available options.
        '';
      };

      themes = lib.mkOption {
        type = lib.types.attrsOf themeType;
        default = { };
        example = lib.literalExpression ''
          {
            my-theme = ./themes/my-theme.yaml;
            another-theme = {
              default = {
                colors = {
                  foreground = "e6e6e6";
                  background = "040312";
                };
              };
            };
          }
        '';
        description = ''
          Attribute set of themes to be written to
          {file}`$XDG_CONFIG_HOME/presenterm/themes`.
          The key is the theme name, the value is either a path to a YAML file
          or an attribute set that will be converted to YAML.
        '';
      };

      render = {
        latex = {
          enable = lib.mkEnableOption ''
            LaTeX rendering support via typst and pandoc. They are put into the
            PATH of presenterm, so it finds them at runtime.
          '';
        };

        mermaid = {
          enable = lib.mkEnableOption ''
            Mermaid diagram rendering support via mermaid-cli, which is put
            into the PATH of presenterm.
          '';
        };
      };

      exportPdf = {
        enable = lib.mkEnableOption ''
          PDF export support via weasyprint, which is put into the PATH of
          presenterm.
        '';
      };

      finalPackage = lib.mkOption {
        type = lib.types.package;
        readOnly = true;
        internal = true;
        description = ''
          The presenterm package wrapped with the runtime dependencies
          enabled through the {option}`programs.presenterm.render` and
          {option}`programs.presenterm.exportPdf` options.
        '';
      };
    };

  config = lib.mkIf cfg.enable {
    home.packages = [ finalPackage ];

    programs.presenterm.finalPackage = finalPackage;

    xdg.configFile = lib.mkMerge [
      (lib.mkIf (cfg.settings != { }) {
        "presenterm/config.yaml".source = yamlFormat.generate "presenterm-config.yaml" cfg.settings;
      })

      (mapAttrs' (
        name: value:
        nameValuePair "presenterm/themes/${name}.yaml" {
          source = if isPath value then value else yamlFormat.generate "presenterm-theme-${name}.yaml" value;
        }
      ) cfg.themes)
    ];
  };
}
