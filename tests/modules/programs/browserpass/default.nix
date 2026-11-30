{ lib, pkgs, ... }:

{
  browserpass = ./browserpass.nix;
}
// lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
  browserpass-custom-xdg-config-home = ./custom-xdg-config-home.nix;
}
