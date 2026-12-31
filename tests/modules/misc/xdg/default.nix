{ lib, pkgs, ... }:

{
  xdg-file-gen = ./file-gen.nix;
  xdg-default-locations = ./default-locations.nix;
  xdg-mime-disabled = ./mime-disabled.nix;
  xdg-local-bin-in-path = ./local-bin-in-path.nix;
  xdg-local-bin-not-in-path = ./local-bin-not-in-path.nix;
  xdg-user-dirs-mixed = ./user-dirs-mixed.nix;
  xdg-user-dirs-mixed-current = ./user-dirs-mixed-current.nix;
  xdg-user-dirs-null = ./user-dirs-null.nix;
  xdg-user-dirs-short = ./user-dirs-short.nix;
  xdg-user-dirs-session-vars-legacy = ./user-dirs-session-vars-legacy.nix;
  xdg-user-dirs-session-vars-current = ./user-dirs-session-vars-current.nix;
}
// lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
  xdg-autostart = ./autostart.nix;
  xdg-autostart-readonly = ./autostart-readonly.nix;
  xdg-autostart-readonly-empty = ./autostart-readonly-empty.nix;
}
