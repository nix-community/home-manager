{
  programs.command-code = {
    enable = true;

    settings = {
      model = "command-code";
      theme = "dark";
      compactMode = "default";
    };
  };

  nmt.script = ''
    assertFileExists home-files/.commandcode/config.json
    assertFileContent home-files/.commandcode/config.json ${./expected.json}
  '';
}
