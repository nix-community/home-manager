{
  config,
  lib,
  pkgs,
  ...
}:
{
  programs.karabiner-elements.enable = true;

  assertions = [
    {
      assertion = lib.elem pkgs.karabiner-elements config.home.packages;
      message = "Karabiner-Elements must be installed when a package is configured.";
    }
  ];
}
