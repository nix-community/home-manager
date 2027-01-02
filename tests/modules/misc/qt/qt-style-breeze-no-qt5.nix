{ config, ... }:

let
  mkStub =
    name:
    config.lib.test.mkStubPackage {
      inherit name;
      buildScript = ''
        mkdir -p $out/share
        touch $out/share/${name}
      '';
    };
in
{
  qt = {
    enable = true;
    enableQt5 = false;
    style.name = "breeze";
  };

  nixpkgs.overlays = [
    (_final: prev: {
      kdePackages = prev.kdePackages.overrideScope (
        _: _: {
          breeze = (mkStub "breeze") // {
            qt5 = mkStub "breeze-qt5";
          };
        }
      );
    })
  ];

  nmt.script = ''
    assertFileExists home-path/share/breeze
    assertPathNotExists home-path/share/breeze-qt5
  '';
}
