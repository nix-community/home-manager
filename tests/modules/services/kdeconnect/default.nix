{ lib, pkgs, ... }:

lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
  kdeconnect-devices = ./devices.nix;
  kdeconnect-disabled = ./disabled.nix;
  kdeconnect-invalid-device-id = ./invalid-device-id.nix;
}
