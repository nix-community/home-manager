{
  programs.gophie = {
    enable = true;
    settings = {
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
  };

  nmt.script =
    let
      configFile = "home-files/Gophie/config.ini";
    in
    ''
      assertFileExists ${configFile}
      assertFileContent ${configFile} ${./config.ini}
    '';
}
