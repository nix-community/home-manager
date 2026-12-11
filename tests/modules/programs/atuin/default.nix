{ lib, pkgs, ... }:

{
  atuin-bash = ./bash.nix;
  atuin-empty-settings = ./empty-settings.nix;
  atuin-example-settings = ./example-settings.nix;
  atuin-fish = ./fish.nix;
  atuin-no-shell = ./no-shell.nix;
  atuin-zsh = ./zsh.nix;
  atuin-set-flags = ./set-flags.nix;
  atuin-theme = ./theme.nix;
  atuin-nushell = ./nushell.nix;
  atuin-nushell-fzf-order = ./nushell-fzf-order.nix;
}
// lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
  atuin-daemon = ./daemon.nix;
  atuin-daemon-legacy-socket-path = ./daemon-legacy-socket-path.nix;
}
