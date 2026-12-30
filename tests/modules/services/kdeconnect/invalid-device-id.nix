{
  services.kdeconnect = {
    enable = true;
    devices."bad/id".settings.Plugins.kdeconnect_clipboardEnabled = false;
  };

  test.asserts.assertions.expected = [
    "KDE Connect device IDs may only contain letters, digits, underscores and hyphens."
  ];
}
