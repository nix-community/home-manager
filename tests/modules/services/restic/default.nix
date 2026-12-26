{ lib, pkgs, ... }:

lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
  restic-helper-only-shell-expansion = ./helper-only-shell-expansion.nix;
  restic-shell-expression-assertion = ./shell-expression-assertion.nix;
  restic-unit-files = ./unit-files.nix;
}
