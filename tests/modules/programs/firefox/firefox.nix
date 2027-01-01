{ lib, pkgs, ... }:
import ./common.nix {
  inherit lib pkgs;
  name = "firefox";
}
