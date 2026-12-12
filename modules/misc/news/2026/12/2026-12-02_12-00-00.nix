{ config, ... }:
{
  time = "2026-12-02T17:00:00+00:00";
  condition = config.wayland.windowManager.river-classic.enable;
  message = ''
    'wayland.windowManager.river' has been renamed to
    'wayland.windowManager.river-classic', matching Nixpkgs.
  '';
}
