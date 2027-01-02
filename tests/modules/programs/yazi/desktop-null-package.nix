{
  programs.yazi = {
    enable = true;
    package = null;
    desktopIntegration = {
      terminal = "kitty";
      fileManager.enable = true;
      fileChooser.enable = true;
    };
  };

  test.asserts.assertions.expected = [
    "Yazi desktop integration requires programs.yazi.package to be set."
  ];
}
