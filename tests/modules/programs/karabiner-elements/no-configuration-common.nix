{ mutable }:
{ config, ... }:
{
  programs.karabiner-elements = {
    enable = true;
    settings = { };
    immutable = !mutable;
  };

  assertions = [
    {
      assertion = !(config.home.activation ? karabinerElementsMutableSettings);
      message = "Empty Karabiner-Elements settings must not register mutable activation.";
    }
    {
      assertion = !(config.home.activation ? karabinerElementsImmutableSettings);
      message = "Empty Karabiner-Elements settings must not register immutable cleanup.";
    }
  ];

  test.asserts.warnings.expected = [ ];

  nmt.script = ''
    config_file=$TESTED/home-files/.config/karabiner/karabiner.json
    assertPathNotExists $config_file
  '';
}
