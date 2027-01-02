{
  programs.syft.enable = true;

  nmt.script = ''
    assertPathNotExists home-files/.config/syft/config.yaml
  '';
}
