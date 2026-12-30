{
  services.kdeconnect = {
    enable = false;
    devices.phone.settings.Plugins.kdeconnect_clipboardEnabled = false;
  };

  nmt.script = ''
    assertPathNotExists home-files/.config/kdeconnect/phone/config
    assertPathNotExists home-files/.config/systemd/user/kdeconnect.service
  '';
}
