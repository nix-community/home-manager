{ config, ... }:
{
  programs.karabiner-elements = {
    mutableSettings = true;
    settings = {
      profiles = [ { name = "Default profile"; } ];
    };
  };
  assertions = [
    {
      assertion = !(config.home.activation ? karabinerElementsMutableSettings);
      message = "Disabled Karabiner-Elements must not register mutable activation.";
    }
    {
      assertion = !(config.home.activation ? karabinerElementsImmutableSettings);
      message = "Disabled Karabiner-Elements must not register immutable cleanup.";
    }
  ];
  nmt.script = ''
    assertPathNotExists home-files/.config/karabiner-elements/config.toml
  '';
}
