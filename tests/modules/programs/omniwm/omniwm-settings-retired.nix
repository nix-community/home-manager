{ config, pkgs, ... }:
let
  hmPkgs = pkgs.extend (
    _self: _super: {
      omniwm = config.lib.test.mkStubPackage {
        name = "omniwm";
        version = "0.9.0";
        buildScript = ''
          mkdir -p $out/Applications/OmniWM.app/Contents/MacOS
          touch $out/Applications/OmniWM.app/Contents/MacOS/OmniWM
          chmod 755 $out/Applications/OmniWM.app/Contents/MacOS/OmniWM
        '';
      };
    }
  );
in
{
  xdg.enable = true;

  programs.omniwm = {
    enable = true;
    package = hmPkgs.omniwm;

    settings = {
      schemaVersion = 3;
      appearance.mode = "dark";
      gaps.size = 8.0;
      niri = {
        edgePeek = true;
        macOSFusion = false;
      };
      monitorNiriOverrides = [
        { edgePeek = true; }
      ];
    };
  };

  test.asserts.warnings.expected = [
    ''
      programs.omniwm.settings contains settings that OmniWM 0.9.0 and
      later no longer accept in settings.luau:

        schemaVersion
        appearance.mode
        niri.macOSFusion
        niri.edgePeek
        monitorNiriOverrides[].edgePeek

      OmniWM cannot load a settings.luau that contains unknown
      settings. Remove these settings or move them to their
      replacements, see <https://github.com/BarutSRB/OmniWM>.
    ''
  ];

  nmt.script = ''
    assertFileExists "home-files/.config/omniwm/settings.luau"
  '';
}
