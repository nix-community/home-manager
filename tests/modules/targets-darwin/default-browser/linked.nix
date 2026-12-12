{
  config,
  lib,
  pkgs,
  ...
}:

let
  fixture = import ./fixture.nix { inherit config lib pkgs; };
  directory = "Applications/Linked Browsers";
in
{
  imports = [
    (fixture.expectRequest {
      inherit (fixture) source;
      destination = fixture.installedAt directory;
    })
  ];

  home.packages = [ fixture.browser ];
  targets.darwin = {
    copyApps.enable = false;
    linkApps = {
      inherit directory;
      enable = true;
    };
    defaultBrowser.package = fixture.browser;
  };
}
