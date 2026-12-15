{
  config,
  lib,
  pkgs,
  ...
}:
let
  targetPath =
    if pkgs.stdenv.hostPlatform.isDarwin then
      "home-files/Library/Application Support/senpai/senpai.scfg"
    else
      "home-files/.config/senpai/senpai.scfg";
in
{
  config = {
    xdg.enable = false;

    programs.senpai = {
      enable = true;
      package = config.lib.test.mkStubPackage { };
      config = {
        address = "irc.libera.chat";
        nickname = "Guest123456";
      };
    };

    nmt.script = ''
      assertFileContent \
        "${targetPath}" \
        ${./empty-settings-expected.conf}
    ''
    + lib.optionalString pkgs.stdenv.hostPlatform.isDarwin ''
      assertPathNotExists home-files/.config/senpai/senpai.scfg
    '';
  };
}
