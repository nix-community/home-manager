{
  fonts.fontconfig.enable = true;

  nmt.script = ''
    assertPathNotExists home-files/.config/fontconfig/conf.d/52-hm-default-fonts.conf
  '';
}
