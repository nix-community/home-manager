{ lib, pkgs, ... }:

lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
  radicle-darwin-unsupported = ./darwin-unsupported.nix;
}
