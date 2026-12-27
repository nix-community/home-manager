{ pkgs, ... }:

{
  programs.zapfast = {
    enable = true;
    autostart = true;
  };
  xdg.autostart.enable = true;

  test.stubs.zapfast = {
    outPath = null;
    buildScript = ''
      mkdir -p $out/share/applications
      echo >$out/share/applications/zapfast.desktop
    '';
  };

  nmt.script = ''
    assertDirectoryExists home-files/.config/autostart

    assertFileExists home-files/.config/autostart/zapfast.desktop
    assertFileContent home-files/.config/autostart/zapfast.desktop \
      ${pkgs.zapfast}/share/applications/zapfast.desktop
  '';
}
