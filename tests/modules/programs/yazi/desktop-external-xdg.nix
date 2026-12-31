{
  programs.yazi = {
    enable = true;
    desktopIntegration = {
      terminal = "kitty";
      fileManager.enable = true;
      fileChooser.enable = true;
    };
  };

  nmt.script = ''
    data=home-files/.local/share
    assertFileContent "$data/xdg-desktop-portal/portals/yazi.portal" ${./yazi.portal}
    assertFileExists "$data/dbus-1/services/org.freedesktop.impl.portal.desktop.yazi.service"
    assertFileExists "$data/dbus-1/services/org.freedesktop.FileManager1.service"
    assertPathNotExists home-files/.config/xdg-desktop-portal/portals.conf
    assertPathNotExists home-files/.config/mimeapps.list
  '';
}
