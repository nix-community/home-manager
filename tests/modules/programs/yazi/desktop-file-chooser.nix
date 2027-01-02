{ pkgs, ... }:

{
  programs.yazi = {
    enable = true;
    desktopIntegration = {
      terminal = "foot";
      fileChooser.enable = true;
    };
  };

  xdg.portal = {
    enable = true;
    extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
    config.common.default = "gtk";
  };

  nmt.script = ''
    data=home-files/.local/share
    assertFileContent home-files/.config/yazi/cli.toml ${pkgs.writeText "cli.toml" ''
      [desktop]
      terminal = "foot"
    ''}
    assertFileContent "$data/dbus-1/services/org.freedesktop.impl.portal.desktop.yazi.service" \
      ${pkgs.writeText "file-chooser.service" ''
        [D-BUS Service]
        Name=org.freedesktop.impl.portal.desktop.yazi
        Exec=@yazi@/bin/ya desktop serve --portal
      ''}
    assertFileContent home-path/share/xdg-desktop-portal/portals/yazi.portal ${./yazi.portal}
    assertFileContent home-files/.config/xdg-desktop-portal/portals.conf \
      ${pkgs.writeText "portals.conf" ''
        [preferred]
        default=gtk
        org.freedesktop.impl.portal.FileChooser=yazi
      ''}
    assertPathNotExists "$data/dbus-1/services/org.freedesktop.FileManager1.service"
    assertPathNotExists home-files/.config/mimeapps.list
  '';
}
