{ config, ... }:
{
  time = "2026-12-01T18:56:14+00:00";
  condition = config.qt.enable;
  message = ''
    The `kde` Qt platform theme no longer installs `systemsettings`, which is
    a standalone Plasma application rather than part of the theme.
  '';
}
