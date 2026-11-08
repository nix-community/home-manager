{ lib, pkgs, ... }:
lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
  karabiner-elements-basic-configuration-mutable-package = ./basic-configuration-mutable-package.nix;
  karabiner-elements-basic-configuration-mutable-no-package = ./basic-configuration-mutable-no-package.nix;
  karabiner-elements-disabled = ./disabled.nix;
  karabiner-elements-no-configuration-mutable = ./no-configuration-mutable.nix;
  karabiner-elements-no-configuration-immutable = ./no-configuration-immutable.nix;

}
// lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
  karabiner-elements-linux = ./linux.nix;
}
