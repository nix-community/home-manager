{ config, ... }:
{
  time = "2026-12-01T18:56:14+00:00";
  condition = config.qt.enable;
  message = ''
    The `kde` Qt platform theme no longer installs `systemsettings`, which is
    a standalone Plasma application rather than part of the theme.

    A new option `qt.enableQt5` allows opting out of the Qt5 packages that
    are auto-detected from `qt.platformTheme.name` and `qt.style.name`, which
    is useful for a Qt6-only setup. Packages set explicitly in
    `qt.platformTheme.package` or `qt.style.package` are still installed.

    Styles that only exist for Qt5, such as `bb10dark` and `motif`, warn and
    install nothing when `qt.enableQt5 = false`.
  '';
}
