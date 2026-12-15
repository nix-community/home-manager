{
  programs.ov = {
    enable = true;
    settings = {
      General = {
        TabWidth = 4;
        Prompt.Normal.ShowFilename = false;
      };
      KeyBind = {
        page_half_down = [ "d" ];
        page_half_up = [ "u" ];
        delimiter = [ "ctrl+d" ];
      };
    };
  };

  nmt.script = ''
    assertFileContent home-files/.config/ov/config.yaml \
      ${./expected-config.yaml}
  '';
}
