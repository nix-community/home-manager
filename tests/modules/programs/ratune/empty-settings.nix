{
  programs.ratune = {
    enable = true;
    package = null;
  };

  nmt.script = ''
    assertPathNotExists home-path/bin/ratune
    assertPathNotExists home-files/.config/ratune/config.toml
  '';
}
