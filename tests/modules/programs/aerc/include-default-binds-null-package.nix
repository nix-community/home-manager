{
  programs.aerc = {
    enable = true;
    package = null;
    includeDefaultBinds = true;
  };

  test.asserts.assertions.expected = [
    ''
      programs.aerc.includeDefaultBinds reads the default keybindings from
      programs.aerc.package, which is null. Set programs.aerc.package or
      disable programs.aerc.includeDefaultBinds.
    ''
  ];
}
