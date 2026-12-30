{
  services.kdeconnect = {
    enable = true;
    devices = {
      phone.settings.Plugins = {
        kdeconnect_clipboardEnabled = false;
        kdeconnect_shareEnabled = true;
      };
      tablet.settings.Plugins.kdeconnect_shareEnabled = false;
      laptop = { };
    };
  };

  nmt.script = ''
    base=home-files/.config/kdeconnect
    assertFileContent "$base/phone/config" ${./phone.ini}
    assertFileContent "$base/tablet/config" ${./tablet.ini}
    assertPathNotExists "$base/laptop/config"

    service=home-files/.config/systemd/user/kdeconnect.service
    assertFileContent "$(normalizeStorePaths "$service")" ${./kdeconnect.service}
  '';
}
