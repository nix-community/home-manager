{
  programs.ov = {
    enable = false;
    settings.General.TabWidth = 4;
  };

  nmt.script = ''
    assertPathNotExists home-files/.config/ov/config.yaml
  '';
}
