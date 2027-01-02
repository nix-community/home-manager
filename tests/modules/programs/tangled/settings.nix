{ config, ... }:

{
  programs.tangled = {
    enable = true;
    package = config.lib.test.mkStubPackage { };
    settings = {
      repo.default-knot = "knot1.tangled.sh";
      ui = {
        pager = [
          "less"
          "-FRX"
        ];
        hyperlinks = "always";
      };
    };
  };

  nmt.script = ''
    assertFileExists home-files/.config/tangled/config.toml
    assertFileContent home-files/.config/tangled/config.toml \
      ${./config.toml}
  '';
}
