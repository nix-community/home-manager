{ config, ... }:

{
  programs.ratune = {
    enable = true;
    package = config.lib.test.mkStubPackage {
      name = "ratune";
      buildScript = "mkdir -p $out/bin; touch $out/bin/ratune";
    };
    settings = {
      server = {
        url = "https://music.example.org";
        username = "alice";
      };
      ui.general.show_volume_indicator = true;
    };
  };

  nmt.script = ''
    assertFileExists home-path/bin/ratune
    assertFileContent home-files/.config/ratune/config.toml ${./expected.toml}
  '';
}
