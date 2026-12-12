{ config, ... }:

let
  configFile = builtins.toFile "sway.conf" ''
    set $mod Mod4
    bindsym $mod+Return exec foot
  '';
in
{
  home.stateVersion = "27.05";

  wayland.windowManager.sway = {
    enable = true;
    package = config.lib.test.mkStubPackage { outPath = "@sway@"; };
    checkConfig = false;
    inherit configFile;
  };

  nmt.script = ''
    assertFileExists home-files/.config/sway/config
    assertFileContent home-files/.config/sway/config ${configFile}
  '';
}
