{ pkgs, ... }:

{
  programs.keepassxc = {
    enable = true;
    autostart = true;
  };
  xdg.autostart.enable = true;

  test.stubs.keepassxc = {
    outPath = null;
    buildScript = ''
      mkdir -p $out/share/applications
      echo >$out/share/applications/org.keepassxc.KeePassXC.desktop
    '';
  };

  nmt.script = ''
    assertDirectoryExists home-files/.config/autostart

    assertFileExists home-files/.config/autostart/org.keepassxc.KeePassXC.desktop
    assertFileContent home-files/.config/autostart/org.keepassxc.KeePassXC.desktop \
      ${pkgs.keepassxc}/share/applications/org.keepassxc.KeePassXC.desktop
  '';
}
