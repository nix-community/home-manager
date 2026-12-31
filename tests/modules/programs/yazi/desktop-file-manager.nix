{ pkgs, ... }:

{
  programs.yazi = {
    enable = true;
    desktopIntegration = {
      terminal = "kitty";
      fileManager.enable = true;
    };
  };

  xdg.mimeApps.enable = true;

  nmt.script = ''
    data=home-files/.local/share
    assertFileContent home-files/.config/yazi/cli.toml ${pkgs.writeText "cli.toml" ''
      [desktop]
      terminal = "kitty"
    ''}
    assertFileContent "$data/dbus-1/services/org.freedesktop.FileManager1.service" \
      ${pkgs.writeText "file-manager.service" ''
        [D-BUS Service]
        Name=org.freedesktop.FileManager1
        Exec=@yazi@/bin/ya desktop serve
      ''}
    assertFileContent home-path/share/applications/yazi.desktop ${./yazi.desktop}
    assertFileContains home-files/.config/mimeapps.list 'inode/directory=yazi.desktop'
    assertPathNotExists "$data/xdg-desktop-portal/portals/yazi.portal"
    assertPathNotExists "$data/dbus-1/services/org.freedesktop.impl.portal.desktop.yazi.service"
  '';
}
