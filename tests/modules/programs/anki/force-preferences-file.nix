{ config, pkgs, ... }:
let
  fakeAnkiPython = config.lib.test.mkStubPackage {
    name = "python3";
    extraAttrs = {
      isPy3 = true;
      interpreter = pkgs.writeShellScript "fake-anki-python" ''
        mkdir -p "$2"
        touch "$2/prefs21.db"
      '';
    };
  };

  fakeAnki = config.lib.test.mkStubPackage {
    name = "anki";
    extraAttrs = {
      nativeBuildInputs = [ fakeAnkiPython ];
      withAddons = _: fakeAnki;
    };
  };

  prefsFile =
    if pkgs.stdenv.hostPlatform.isDarwin then
      "Library/Application Support/Anki2/prefs21.db"
    else
      "${config.xdg.dataHome}/Anki2/prefs21.db";
in
{
  programs.anki = {
    enable = true;
    package = fakeAnki;
    forcePreferencesFile = true;
  };

  assertions = [
    {
      assertion = config.programs.anki.forcePreferencesFile;
      message = "forcePreferencesFile must be enabled in this test.";
    }
    {
      assertion = config.home.file.${prefsFile}.force;
      message = "forcePreferencesFile must force replacement of prefs21.db.";
    }
  ];

  nmt.script =
    let
      ankiBaseDir =
        if pkgs.stdenv.hostPlatform.isDarwin then
          "home-files/Library/Application Support/Anki2"
        else
          "home-files/.local/share/Anki2";
    in
    ''
      assertFileExists "${ankiBaseDir}/prefs21.db"
    '';
}
