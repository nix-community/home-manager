{
  services.kdeconnect = {
    enable = true;
    devices = {
      phone.settings.Plugins = {
        kdeconnect_clipboardEnabled = false;
        kdeconnect_shareEnabled = true;
      };
      phone.pluginSettings.kdeconnect_share.General.incoming_path = "@inbox,shared";
      tablet.settings.Plugins.kdeconnect_shareEnabled = false;
      tablet.pluginSettings.kdeconnect_share = { };
      laptop.pluginSettings.kdeconnect_clipboard.General.autoShare = false;
    };
  };

  nmt.script = ''
    base=home-files/.config/kdeconnect
    assertFileContent "$base/phone/config" ${./phone.ini}
    assertFileContent "$base/phone/kdeconnect_share/config" ${./share.ini}
    assertFileContent "$base/tablet/config" ${./tablet.ini}
    assertPathNotExists "$base/tablet/kdeconnect_share/config"
    assertPathNotExists "$base/laptop/config"
    assertFileContent "$base/laptop/kdeconnect_clipboard/config" ${./clipboard.ini}

    service=home-files/.config/systemd/user/kdeconnect.service
    assertFileContent "$(normalizeStorePaths "$service")" ${./kdeconnect.service}
  '';
}
