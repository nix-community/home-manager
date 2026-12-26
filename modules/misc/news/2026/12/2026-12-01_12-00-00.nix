{ pkgs, ... }:
{
  time = "2026-12-01T12:00:00+00:00";
  condition = pkgs.stdenv.hostPlatform.isLinux;
  message = ''
    A new module is available: `services.sunsetr`.

    Sunsetr is a blue light filter for Wayland with smooth transitions.
  '';
}
