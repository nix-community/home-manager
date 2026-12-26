{
  programs.herdr = {
    enable = true;
    package = null;
    integrations.claude-code.enable = true;
  };

  test.asserts.assertions.expected = [
    ''
      `programs.herdr.integrations.claude-code.enable` requires
      `programs.claude-code.enable`, which manages the settings file the
      hook is registered in.
    ''
    ''
      `programs.herdr.integrations.claude-code.enable` requires
      `programs.herdr.package`, which provides the hook script.
    ''
  ];
}
