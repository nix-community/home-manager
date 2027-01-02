{ pkgs, ... }:
{
  time = "2026-12-01T18:54:07+00:00";
  condition = pkgs.stdenv.hostPlatform.isLinux;
  message = ''
    A new `programs.raffi` module is available for the raffi Wayland launcher,
    with freeform YAML settings and an optional systemd user service for its
    background server.
  '';
}
