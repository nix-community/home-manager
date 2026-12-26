{
  config,
  lib,
  pkgs,
  ...
}:

let
  fixture = import ./fixture.nix { inherit config lib pkgs; };
  directory = "Applications/Copied Browsers";
in
{
  imports = [
    (fixture.expectRequest {
      inherit (fixture) source;
      destination = fixture.installedAt directory;
      after = [ "copyApps" ];
    })
  ];

  xdg.enable = false;
  home.packages = [ fixture.browser ];
  targets.darwin = {
    copyApps = {
      inherit directory;
      enable = true;
    };
    linkApps.enable = false;
    defaultBrowser.package = fixture.browser;
  };
}
