{ config, pkgs, ... }:
{
  time = "2026-12-31T13:25:07+00:00";
  condition = config.xdg.autostart.enable && !pkgs.stdenv.hostPlatform.isLinux;
  message = ''
    xdg.autostart: Since XDG Autostart is only supported on Linux, the
    module asserts that it is only enabled on Linux. Hence, you need to
    disable it on other platforms by setting

      xdg.autostart.enable = pkgs.stdenv.hostPlatform.isLinux;
  '';
}
