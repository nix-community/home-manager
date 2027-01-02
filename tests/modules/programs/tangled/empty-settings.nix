{ config, ... }:

{
  programs.tangled = {
    enable = true;
    package = config.lib.test.mkStubPackage { };
  };

  nmt.script = ''
    assertPathNotExists home-files/.config/tangled
  '';
}
