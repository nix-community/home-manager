{ pkgs, ... }:

{
  config = {
    programs.imv = {
      enable = true;
      package = pkgs.writeScriptBin "dummy-imv" "";
      settings = {
        options.suppress_default_binds = true;
        binds.q = "quit";
      };
    };

    nmt.script = ''
      assertFileExists home-files/.config/imv/config
      assertFileContent home-files/.config/imv/config \
          ${./options-before-binds.conf}
    '';
  };
}
