{
  programs = {
    nushell.enable = true;
    starship.enable = true;
  };

  test.stubs.starship.name = "starship";

  nmt.script = ''
    assertFileContains home-files/.config/nushell/config.nu \
      'starship init nu | save -f ($nu.data-dir | path join "vendor/autoload/starship.nu")'
  '';
}
