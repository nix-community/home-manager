{
  programs.keepassxc = {
    enable = true;
    autostart = true;
  };
  xdg.autostart.enable = false;

  test.asserts.assertions.expected = [
    ''
      `xdg.autostart.enable` has to be enabled in order for
      `programs.keepassxc.autostart` to be effective.
    ''
  ];
}
