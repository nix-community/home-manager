{
  lib,
  pkgs,
  config,
  ...
}:
let
  inherit (lib)
    mkIf
    mkEnableOption
    mkPackageOption
    mkOption
    ;

  cfg = config.programs.gophie;
  iniFormat = pkgs.formats.ini { };
in
{
  meta.maintainers = with lib.maintainers; [
    theobori
  ];

  options.programs.gophie = {
    enable = mkEnableOption "gophie";
    package = mkPackageOption pkgs "gophie" { nullable = true; };
    settings = mkOption {
      inherit (iniFormat) type;
      default = { };
      example = {
        Navigation = {
          GOPHERHOME = "gopher.floodgap.com";
          MENU_MOUSE_TRIGGERBUTTON = 3;
          SELECTOR_PREFIX_ENABLED = "yes";
        };
        Network = {
          DEFAULT_CHARSET = "UTF-8";
        };
        Appearance = {
          NAVIGATIONBAR_BACKGROUND = "#248AC2";
          NAVIGATIONBAR_TEXTCOLOR = "#76bce3";
          NAVIGATIONBAR_TEXTHOVERCOLOR = "#ffffff";
          VIEW_BACKGROUND = "#1b1b1b";
          VIEW_TEXTCOLOR = "#e8e8e8";
          ACTIONBAR_BACKGROUND = "#248AC2";
          ACTIONBAR_TEXTCOLOR = "#ffffff";
          ACTIONBAR_INACTIVE_TEXTCOLOR = "#76bce3";
          FILELIST_BACKGROUND = "#1b1b1b";
          MESSAGEVIEW_BACKGROUND_COLOR = "#fcba03";
          MESSAGEVIEW_FOREGROUND_COLOR = "#000000";
          SEARCH_BACKGROUND = "#248AC2";
          SEARCH_TITLECOLOR = "#76bce3";
          SEARCH_TEXTCOLOR = "#e8e8e8";
          PAGE_FONT = "Comic Sans MS";
          PAGE_FONT_SIZE = 11;
          PAGE_ICON_FONT_SIZE = 11;
          PAGE_SELECTION_COLOR = "#cf9a0c";
          PAGE_LINK_COLOR = "#22c75c";
          PAGE_LINENUMBER_COLOR = "#454545";
          DOWNLOAD_SELECTED_COLOR = "#cf9a0c";
          DOWNLOAD_TITLE_COLOR = "#ffffff";
          DOWNLOAD_TEXT_COLOR = "#e0e0e0";
          NAVIGATIONBAR_SELECTION_COLOR = "#145275";
        };
      };
      description = ''
        Configuration settings for gophie. All the available options can be found
        here: <https://github.com/jankammerath/gophie/blob/master/config/config.ini>
      '';
    };
  };

  config = mkIf cfg.enable {
    home.packages = mkIf (cfg.package != null) [ cfg.package ];
    home.file."${config.home.homeDirectory}/Gophie/config.ini" = mkIf (cfg.settings != { }) {
      source = iniFormat.generate "gophie-config" cfg.settings;
    };
  };
}
