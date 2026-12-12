{ lib, pkgs, ... }:

lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
  sway-bar-focused-colors = ./sway-bar-focused-colors.nix;
  sway-bindkeys-to-code-and-extra-config = ./sway-bindkeys-to-code-and-extra-config.nix;
  sway-bindswitches = ./sway-bindswitches.nix;
  sway-default = ./sway-default.nix;
  sway-followmouse = ./sway-followmouse.nix;
  sway-followmouse-legacy = ./sway-followmouse-legacy.nix;
  sway-check-config = ./sway-check-config.nix;
  sway-config-file = ./sway-config-file.nix;
  sway-settings = ./sway-settings.nix;
  sway-modules = ./sway-modules.nix;
  sway-no-xwayland = ./sway-no-xwayland.nix;
  sway-null-config = ./sway-null-config.nix;
  sway-null-package = ./sway-null-package.nix;
  sway-post-2003 = ./sway-post-2003.nix;
  sway-systemd-autostart = ./sway-systemd-autostart.nix;
  sway-systemd-variables = ./sway-systemd-variables.nix;
  sway-upstream-defaults = ./sway-upstream-defaults.nix;
  sway-upstream-defaults-null-package = ./sway-upstream-defaults-null-package.nix;
  sway-workspace-default = ./sway-workspace-default.nix;
  sway-workspace-output = ./sway-workspace-output.nix;
  swaynag-example-settings = ./swaynag-example-settings.nix;
  swaynag-empty-settings = ./swaynag-empty-settings.nix;
}
