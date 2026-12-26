{ lib, pkgs, ... }:

{
  programs.anomaly-hex = {
    enable = true;
    autostart = true;
    package = null;
  };

  test.asserts.assertions.expected =
    lib.optionals (!pkgs.stdenv.hostPlatform.isLinux) [
      (lib.hm.assertions.assertPlatform "programs.anomaly-hex.autostart" pkgs lib.platforms.linux).message
    ]
    ++ [ "programs.anomaly-hex.autostart requires programs.anomaly-hex.package." ];
}
