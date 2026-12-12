{
  dconf.settings = {
    "org/gnome/calculator" = {
      button-mode = "programming";
    };
  };

  dconf.databases.custom = {
    "org/gnome/desktop/interface" = {
      color-scheme = "prefer-dark";
    };
  };

  nmt.script = ''
    assertFileRegex activate \
      'export DCONF_DBUS_RUN_SESSION="env GIO_USE_VFS=local @dbus@/bin/dbus-run-session --dbus-daemon=@dbus@/bin/dbus-daemon "'
    assertFileRegex activate \
      'export DCONF_DBUS_RUN_SESSION="env GIO_USE_VFS=local @dbus@/bin/dbus-run-session --dbus-daemon=@dbus@/bin/dbus-daemon env DCONF_PROFILE='
  '';
}
