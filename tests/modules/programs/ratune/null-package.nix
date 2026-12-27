{
  programs.ratune = {
    enable = true;
    package = null;
    settings.server.url = "https://music.example.org";
  };

  nmt.script = ''
    assertPathNotExists home-path/bin/ratune
    assertFileContains home-files/.config/ratune/config.toml 'url = "https://music.example.org"'
  '';
}
