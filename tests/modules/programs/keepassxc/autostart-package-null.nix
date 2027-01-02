{
  programs.keepassxc = {
    enable = true;
    package = null;
    autostart = true;
  };
  xdg.autostart.enable = true;

  test.asserts.assertions.expected = [
    ''
      `programs.keepassxc.autostart` requires `programs.keepassxc.package` to be
      non-null for the installation of the desktop entry.
    ''
  ];
}
