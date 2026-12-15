{
  programs.eza = {
    enable = true;
    theme = ./example-theme-file-expected.yml;
  };

  nmt.script = ''
    assertFileExists home-files/.config/eza/theme.yml
    assertFileContent \
      home-files/.config/eza/theme.yml \
      ${./example-theme-file-expected.yml}
  '';
}
