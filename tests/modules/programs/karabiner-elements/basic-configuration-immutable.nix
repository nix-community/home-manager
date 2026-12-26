{
  config,
  ...
}:
{
  programs.karabiner-elements = {
    enable = true;
    mutableSettings = false;
    package = null;
    settings = {
      profiles = [
        {
          name = "Default profile";
          selected = true;
          virtual_hid_keyboard = {
            keyboard_type_v2 = "ansi";
          };
        }
      ];
    };
  };

  xdg.configHome = "${config.home.homeDirectory}/custom-config";

  assertions = [
    {
      assertion = !(config.home.activation ? karabinerElementsMutableSettings);
      message = "Immutable Karabiner-Elements settings must run not add activation script.";
    }
    {
      assertion = (config.xdg.configFile ? "karabiner/karabiner.json");
      message = "Immutable Karabiner-Elements settings must be owned by xdg.configFile.";
    }
    {
      assertion = (config.home.activation ? karabinerElementsImmutableSettings);
      message = "Immutable Karabiner-Elements settings must register immutable cleanup.";
    }
  ];

  test.asserts.warnings.expected = [ ];

  nmt.script = ''
    config_file=$TESTED/home-files/custom-config/karabiner/karabiner.json
    assertFileContent $config_file ${./basic-configuration.json}
  '';
}
