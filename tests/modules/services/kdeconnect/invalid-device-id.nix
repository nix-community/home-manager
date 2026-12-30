{
  services.kdeconnect = {
    enable = true;
    devices."bad/id".settings.Plugins.kdeconnect_clipboardEnabled = false;
    devices.phone.pluginSettings."bad/id".General.autoShare = false;
    devices.phone.pluginSettings.config.General.autoShare = false;
  };

  test.asserts.assertions.expected = [
    "KDE Connect device IDs may only contain letters, digits, underscores and hyphens."
    "KDE Connect plugin IDs may only contain letters, digits, underscores and hyphens."
    "KDE Connect reserves 'config' for the device settings file."
  ];
}
