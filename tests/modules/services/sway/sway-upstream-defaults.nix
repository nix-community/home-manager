{ config, ... }:

{
  home.stateVersion = "27.05";

  wayland.windowManager.sway = {
    enable = true;
    package = config.lib.test.mkStubPackage { outPath = "@sway@"; };
    checkConfig = false;
    settings = {
      include = [ "/etc/sway/config.d/*" ];
      set = {
        "$mod" = "Mod4";
        "$term" = "kitty";
      };
      bindsym."$mod+Return" = "exec $term";
      default_border = "pixel 2";
      exec = [ "waybar" ];
    };
  };

  nmt.script = ''
    assertFileExists home-files/.config/sway/config
    assertFileContent $(normalizeStorePaths home-files/.config/sway/config) \
      ${builtins.toFile "expected" ''
        include @sway@/etc/sway/config
        include  {
          /etc/sway/config.d/*
        }
        set  {
          $mod  Mod4
          $term  kitty
        }
        bindsym  {
          $mod+Return  exec $term
        }
        default_border  pixel 2
        exec  {
          waybar
        }

        exec "@dbus@/bin/dbus-update-activation-environment --systemd DISPLAY WAYLAND_DISPLAY SWAYSOCK XDG_CURRENT_DESKTOP XDG_SESSION_ID XDG_SESSION_TYPE NIXOS_OZONE_WL XCURSOR_THEME XCURSOR_SIZE; systemctl --user reset-failed && systemctl --user start sway-session.target && swaymsg -mt subscribe '[]' || true && systemctl --user stop sway-session.target"
      ''}
  '';
}
