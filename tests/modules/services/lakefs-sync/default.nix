{ lib, pkgs, ... }:
{
  lakefs-sync-config = ./config.nix;
  lakefs-sync-duplicate-routes = ./duplicate-routes.nix;
  lakefs-sync-engine = ./engine.nix;
}
// lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin { lakefs-sync-launchd = ./launchd.nix; }
// lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux { lakefs-sync-systemd = ./systemd.nix; }
