{ lib, pkgs, ... }:
{
  config = {
    programs.kitty = {
      enable = true;

      darwinLaunchOptions = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin [
        "--single-instance"
        "--directory=/tmp/my-dir"
        "--listen-on=unix:/tmp/my-socket"
      ];

      settings = {
        scrollback_lines = 10000;
        enable_audio_bell = false;
        update_check_interval = 0;
        background_opacity = 0.5;
        # Test string with leading/trailing spaces
        tab_separator = " | ";
      };

      font.name = "DejaVu Sans";
      font.size = 8;

      keybindings = {
        "ctrl+c" = "copy_or_interrupt";
        "ctrl+f>2" = "set_font_size 20";
      };

      mouseBindings = {
        "ctrl+left click" = "ungrabbed mouse_handle_click selection link prompt";
        "left click" = "ungrabbed no-op";
      };

      actionAliases = {
        "launch_tab" = "launch --cwd=current --type=tab";
        "launch_window" = "launch --cwd=current --type=os-window";
      };

      environment = {
        LS_COLORS = "1";
      };
    };

    nmt.script = ''
      assertFileExists home-files/.config/kitty/kitty.conf
      assertFileContent \
        home-files/.config/kitty/kitty.conf \
        ${./example-settings-expected.conf}
    ''
    + lib.optionalString pkgs.stdenv.hostPlatform.isLinux ''
      assertFileContains activate '@procps@/bin/pkill -USR1 -u $USER kitty || true'
    ''
    + lib.optionalString pkgs.stdenv.hostPlatform.isDarwin ''
      assertFileContains activate '/usr/bin/pkill -USR1 -a -u $USER kitty || true'
      assertFileContent \
        home-files/.config/kitty/macos-launch-services-cmdline \
        ${./example-macos-launch-services-cmdline}
    '';
  };
}
