{ config, ... }:

{
  programs.anomaly-hex = {
    enable = true;
    package = config.lib.test.mkStubPackage { outPath = "@custom-hex@"; };
    autostart = true;
    systemdTarget = "sway-session.target";
  };

  nmt.script = ''
    unit=home-files/.config/systemd/user/hex.service
    assertFileExists "$unit"
    assertFileExists home-files/.config/systemd/user/sway-session.target.wants/hex.service
    assertPathNotExists home-files/.config/systemd/user/graphical-session.target.wants/hex.service

    assertFileContent "$(normalizeStorePaths "$unit")" ${./hex.service}
  '';
}
