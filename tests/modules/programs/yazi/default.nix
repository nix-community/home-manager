{ lib, pkgs, ... }:

{
  yazi-settings = ./settings.nix;
  yazi-init-lua-string = ./init-lua-string.nix;
  yazi-configurations-with-init-lua = ./configurations-with-init-lua.nix;
  yazi-configurations-with-path-init-lua = ./configurations-with-path-init-lua.nix;
  yazi-bash-integration-enabled = ./bash-integration-enabled.nix;
  yazi-configurations = ./configurations.nix;
  yazi-zsh-integration-enabled = ./zsh-integration-enabled.nix;
  yazi-fish-integration-enabled = ./fish-integration-enabled.nix;
  yazi-nushell-integration-enabled = ./nushell-integration-enabled.nix;
}
// lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
  yazi-desktop-external-xdg = ./desktop-external-xdg.nix;
  yazi-desktop-file-manager = ./desktop-file-manager.nix;
  yazi-desktop-file-chooser = ./desktop-file-chooser.nix;
  yazi-desktop-null-package = ./desktop-null-package.nix;
}
