{ config, ... }:

{
  nix.package = config.lib.test.mkStubPackage { name = "my-test-nix"; };

  programs.nh = {
    enable = true;
    clean.enable = true;
  };

  nmt.script = ''
    serviceFile=home-files/.config/systemd/user/nh-clean.service

    assertFileExists $serviceFile
    assertFileRegex $serviceFile '^Environment=PATH=/nix/store/[a-z0-9]*-my-test-nix/bin$'
  '';
}
