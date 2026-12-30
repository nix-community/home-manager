{
  services.kdeconnect = {
    enable = false;
    devices.phone.settings.Plugins.kdeconnect_clipboardEnabled = false;
    devices.phone.pluginSettings.kdeconnect_clipboard.General.autoShare = false;
  };

  nmt.script = ''
    assertPathNotExists home-files/.config/kdeconnect/phone/config
    assertPathNotExists home-files/.config/kdeconnect/phone/kdeconnect_clipboard/config
    assertPathNotExists home-files/.config/systemd/user/kdeconnect.service
  '';
}
