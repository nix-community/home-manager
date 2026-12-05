{ config, ... }:

{
  home.stateVersion = "27.05";

  wayland.windowManager.sway = {
    enable = true;
    package = config.lib.test.mkStubPackage { outPath = "@sway@"; };
    checkConfig = false;
    systemd.variables = [
      "XCURSOR_THEME"
      "XCURSOR_SIZE"
    ];
  };

  nmt.script = ''
    assertFileExists home-files/.config/sway/config
    assertFileContent $(normalizeStorePaths home-files/.config/sway/config) \
      ${builtins.toFile "expected" ''
        include  {
          @sway@/etc/sway/config
        }

        exec  {
          "@dbus@/bin/dbus-update-activation-environment --systemd \
            XCURSOR_THEME \
            XCURSOR_SIZE; \
          systemctl --user reset-failed && \
          systemctl --user start sway-session.target && \
          swaymsg -mt subscribe '[]' || true && \
          systemctl --user stop sway-session.target"
        }

      ''}
  '';
}
