{
  programs.rift-wm = {
    enable = true;
  };

  nmt.script = ''
    assertPathNotExists "home-files/.config/rift"
  '';
}
