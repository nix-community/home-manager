{
  programs.presenterm = {
    enable = true;
    settings = {
      defaults = {
        theme = "dark";
        image_protocol = "kitty-local";
      };
      options = {
        implicit_slide_ends = false;
        incremental_lists = false;
      };
    };
    themes.my-theme = {
      default = {
        colors = {
          foreground = "e6e6e6";
          background = "040312";
        };
      };
    };
  };

  nmt.script = ''
    assertFileExists home-files/.config/presenterm/config.yaml
    assertFileContent home-files/.config/presenterm/config.yaml ${./basic-expected.yaml}
    assertFileExists home-files/.config/presenterm/themes/my-theme.yaml
    assertFileContent home-files/.config/presenterm/themes/my-theme.yaml ${./my-theme-expected.yaml}
  '';
}
