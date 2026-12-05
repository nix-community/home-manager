{
  config,
  lib,
  pkgs,
  ...
}:

{
  imports = [ ./deprecated-config-warning.nix ];

  wayland.windowManager.sway = {
    enable = true;
    package = config.lib.test.mkStubPackage { outPath = "@sway@"; };
    checkConfig = false;
    # overriding findutils causes issues
    config.menu = "${pkgs.dmenu}/bin/dmenu_run";
    config.bindkeysToCode = true;
    extraConfigEarly = ''
      import $HOME/.cache/wal/colors-sway
    '';
    extraConfig = ''
      exec_always pkill flashfocus; flasfocus &
    '';
  };

  test.asserts.warnings.expected = lib.mkAfter [
    ''
      The option `wayland.windowManager.sway.extraConfigEarly' is deprecated, use
      `wayland.windowManager.sway.settings' instead.''
    ''
      The option `wayland.windowManager.sway.extraConfig' is deprecated, use
      `wayland.windowManager.sway.settings' instead.''
  ];

  nmt.script = ''
    assertFileExists home-files/.config/sway/config
    assertFileContent home-files/.config/sway/config \
      ${./sway-bindkeys-to-code-and-extra-config.conf}
  '';
}
