{
  programs.zapfast = {
    enable = true;
    package = null;
    autostart = true;
  };
  xdg.autostart.enable = true;

  test.asserts.assertions.expected = [
    ''
      `programs.zapfast.autostart` requires `programs.zapfast.package` to be
      non-null for the installation of the desktop entry.
    ''
  ];
}
