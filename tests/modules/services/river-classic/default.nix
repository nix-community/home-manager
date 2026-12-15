{ lib, pkgs, ... }:

lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
  river-classic-configuration = ./configuration.nix;
  river-classic-renamed-options = ./renamed-options.nix;
}
