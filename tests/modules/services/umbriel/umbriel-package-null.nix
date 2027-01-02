{
  wayland.windowManager.umbriel = {
    enable = true;
    package = null;
    systemd.enable = false;
    checkConfig = false;
    settings = {
      keybinds = {
        "Mod+Return" = "spawn kitty";
        "Mod" = "spawn noctalia msg panel-toggle launcher";
        "Mod+Q" = "window-close";
      };
      appearance = {
        prefer_no_csd = true;
        border_width = 2;
        outer_border_width = 0;
      };
    };
  };

  # A real derivation, so the portal files below can be linked into `home-path`.
  test.stubs.xdg-desktop-portal-umbriel = {
    outPath = null;
    buildScript = ''
      mkdir -p $out/share/xdg-desktop-portal/portals

      touch $out/share/xdg-desktop-portal/portals/umbriel.portal
      touch $out/share/xdg-desktop-portal/umbriel-portals.conf
    '';
  };

  nmt.script = ''
    umbrielConfig=home-files/.config/umbriel/config.toml

    assertFileExists "$umbrielConfig"
    assertFileContent "$umbrielConfig" "${./umbriel-example-settings-expected.toml}"

    assertFileExists home-path/share/xdg-desktop-portal/portals/umbriel.portal
    assertFileExists home-path/share/xdg-desktop-portal/umbriel-portals.conf
  '';
}
