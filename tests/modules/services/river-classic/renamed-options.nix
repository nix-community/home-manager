{
  config,
  lib,
  options,
  ...
}:

let
  oldPrefix = [
    "wayland"
    "windowManager"
    "river"
  ];
  newPrefix = [
    "wayland"
    "windowManager"
    "river-classic"
  ];
  renamedWarning =
    path:
    let
      oldOpt = lib.showOption (oldPrefix ++ path);
      newOpt = lib.showOption (newPrefix ++ path);
      inherit (lib.getAttrFromPath (oldPrefix ++ path) options) files;
    in
    "The option `${oldOpt}' defined in ${lib.showFiles files} has been renamed to `${newOpt}'.";
in
{
  wayland.windowManager.river = {
    enable = lib.mkDefault true;
    xwayland.enable = lib.mkForce false;
    extraConfig = lib.mkIf true "rivertile &";
  };

  test.asserts.warnings.expected = map renamedWarning [
    [ "extraConfig" ]
    [
      "xwayland"
      "enable"
    ]
    [ "enable" ]
  ];

  assertions = [
    {
      assertion = config.wayland.windowManager.river-classic.enable;
      message = "Legacy river.enable should forward to river-classic.enable.";
    }
    {
      assertion = !config.wayland.windowManager.river-classic.xwayland.enable;
      message = "Legacy river.xwayland.enable should forward mkForce.";
    }
  ];

  nmt.script = ''
    assertFileExists home-files/.config/river/init
    assertFileContains home-files/.config/river/init "rivertile &"
  '';
}
