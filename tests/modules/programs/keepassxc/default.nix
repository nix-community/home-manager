{ lib, pkgs, ... }:

{
  keepassxc-autostart-with-xdg-disabled = ./autostart-with-xdg-disabled.nix;
  keepassxc-default-settings = ./default-settings.nix;
  keepassxc-example-settings = ./example-settings.nix;
}
// lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
  keepassxc-autostart = ./autostart.nix;
  keepassxc-autostart-package-null = ./autostart-package-null.nix;
}
