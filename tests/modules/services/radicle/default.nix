{ lib, pkgs, ... }:

lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
  services-radicle-environment = ./environment.nix;
}
// lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
  radicle-darwin-unsupported = ./darwin-unsupported.nix;
}
