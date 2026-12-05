{
  home.stateVersion = "27.05";

  wayland.windowManager.sway = {
    enable = true;
    package = null;
    checkConfig = false;
    systemd.enable = false;
  };

  nmt.script = ''
    assertFileExists home-files/.config/sway/config
    assertFileContent home-files/.config/sway/config \
      ${builtins.toFile "expected" ""}
  '';
}
