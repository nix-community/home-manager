{ lib, pkgs, ... }:

lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
  omniwm = ./omniwm.nix;
  omniwm-settings = ./omniwm-settings.nix;
  omniwm-settings-retired = ./omniwm-settings-retired.nix;
  omniwm-settings-toml = ./omniwm-settings-toml.nix;
}
