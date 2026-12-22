{
  programs.scooter = {
    enable = true;
  };

  test.stubs.scooter.name = "scooter";

  mnt.script = ''
    assertPathNotExists home-files/.config/scooter
  '';
}
