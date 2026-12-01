{ config, pkgs, ... }:
{
  programs.ghostty = {
    enable = true;
    package = config.lib.test.mkStubPackage {
      outPath = null;
      extraAttrs.shell_integration = "/dummy/shell-integration";
    };
    enableNushellIntegration = true;
  };

  programs.nushell.enable = true;

  nmt.script =
    let
      nushellConfigDir =
        if pkgs.stdenv.hostPlatform.isDarwin && !config.xdg.enable then
          "home-files/Library/Application Support/nushell"
        else
          "home-files/.config/nushell";
    in
    ''
      assertFileExists "${nushellConfigDir}/config.nu"
      assertFileContains "${nushellConfigDir}/config.nu" \
        "source /dummy/shell-integration/nushell/vendor/autoload/ghostty.nu"
      assertFileContains "${nushellConfigDir}/config.nu" \
        "use ghostty *"
    '';
}
