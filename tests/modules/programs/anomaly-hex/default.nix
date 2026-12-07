{ lib, pkgs, ... }:

{
  anomaly-hex-settings = ./settings.nix;
  anomaly-hex-null-package = ./null-package.nix;
}
// lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
  anomaly-hex-autostart = ./autostart.nix;
}
