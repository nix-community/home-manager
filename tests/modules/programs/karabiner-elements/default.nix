{ lib, pkgs, ... }:
lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
  karabiner-elements-basic-configuration-mutable = ./basic-configuration-mutable.nix;
  karabiner-elements-basic-configuration-immutable-package = ./basic-configuration-immutable.nix;
  karabiner-elements-disabled = ./disabled.nix;
  karabiner-elements-no-configuration-mutable = ./no-configuration-mutable.nix;
  karabiner-elements-no-configuration-immutable = ./no-configuration-immutable.nix;
  karabiner-with-package = ./with-package.nix;
  karabiner-with-no-package = ./with-no-package.nix;

}
// lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
  karabiner-elements-linux = ./linux.nix;
}
