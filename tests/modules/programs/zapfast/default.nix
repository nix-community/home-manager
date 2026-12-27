{ lib, pkgs, ... }:

{
  zapfast-autostart-with-xdg-disabled = ./autostart-with-xdg-disabled.nix;
  zapfast-empty-settings = ./empty-settings.nix;
  zapfast-mutable-settings = ./mutable-settings.nix;
  zapfast-settings = ./settings.nix;
}
// lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
  zapfast-autostart = ./autostart.nix;
  zapfast-autostart-package-null = ./autostart-package-null.nix;
}
