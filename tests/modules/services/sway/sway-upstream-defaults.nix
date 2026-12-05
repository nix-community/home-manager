{ config, ... }:

{
  home.stateVersion = "27.05";

  wayland.windowManager.sway = {
    enable = true;
    package = config.lib.test.mkStubPackage { outPath = "@sway@"; };
    checkConfig = false;
    systemd.enable = false;
    settings.set."$term" = "kitty";
  };

  nmt.script = ''
    assertFileExists home-files/.config/sway/config
    assertFileContent $(normalizeStorePaths home-files/.config/sway/config) \
      ${builtins.toFile "expected" ''
        include  {
          @sway@/etc/sway/config
        }

        set  {
          $term  kitty
        }

      ''}
  '';
}
