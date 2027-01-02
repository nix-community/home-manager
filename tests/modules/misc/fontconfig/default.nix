{ lib, pkgs, ... }:

{
  fontconfig-no-font-package = ./no-font-package.nix;
  fontconfig-single-font-package = ./single-font-package.nix;
  fontconfig-multiple-font-packages = ./multiple-font-packages.nix;

  fontconfig-default-fonts = ./default-fonts.nix;
  fontconfig-default-rendering = ./default-rendering.nix;
  fontconfig-custom-rendering = ./custom-rendering.nix;
  fontconfig-extra-config-files = ./extra-config-files.nix;
  fontconfig-fonts = ./fonts.nix;
  fontconfig-force-overwrite = ./force-overwrite.nix;

  fontconfig-legacy-default-configFile-toggle = ./legacy-default-configFile-toggle.nix;
}
// lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
  fontconfig-standalone-fallback = ./standalone-fallback.nix;
}
