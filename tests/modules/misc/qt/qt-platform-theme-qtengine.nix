{ config, ... }:

{
  qt = {
    enable = true;
    platformTheme.name = "qtengine";
  };

  nixpkgs.overlays = [
    (_final: _prev: {
      qtengine = config.lib.test.mkStubPackage {
        name = "qtengine";
        buildScript = ''
          mkdir -p $out/share
          touch $out/share/qtengine
        '';
      };
    })
  ];

  nmt.script = ''
    assertFileRegex home-path/etc/profile.d/hm-session-vars.sh \
      'QT_QPA_PLATFORMTHEME="qtengine"'
    assertFileExists home-path/share/qtengine
  '';
}
