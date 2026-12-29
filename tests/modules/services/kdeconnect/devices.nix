{ pkgs, ... }:

{
  services.kdeconnect = {
    enable = true;
    package = pkgs.runCommand "kdeconnect" { } ''
      mkdir -p "$out/${pkgs.qt6.qtbase.qtPluginPrefix}/kdeconnect"
      touch "$out/${pkgs.qt6.qtbase.qtPluginPrefix}/kdeconnect"/kdeconnect_{clipboard,share}.so
    '';
    devices = {
      phone.enabledPlugins = [ "clipboard" ];
      tablet.enabledPlugins = [ ];
      laptop = { };
    };
  };

  nmt.script = ''
    base=home-files/.config/kdeconnect
    assertFileContent "$base/phone/config" ${builtins.toFile "phone.ini" ''
      [Plugins]
      kdeconnect_clipboardEnabled=true
      kdeconnect_shareEnabled=false
    ''}
    assertFileContent "$base/tablet/config" ${builtins.toFile "tablet.ini" ''
      [Plugins]
      kdeconnect_clipboardEnabled=false
      kdeconnect_shareEnabled=false
    ''}
    assertPathNotExists "$base/laptop/config"
  '';
}
