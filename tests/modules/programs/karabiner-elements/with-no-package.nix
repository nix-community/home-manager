{
  config,
  lib,
  pkgs,
  ...
}:
{
  programs.karabiner-elements = {
    enable = false;
    package = null;
  };

  assertions = [
    {
      assertion = !(lib.elem pkgs.karabiner-elements config.home.packages);
      message = "Karabiner-Elements must not be installed when no package is configured.";
    }
  ];
}
