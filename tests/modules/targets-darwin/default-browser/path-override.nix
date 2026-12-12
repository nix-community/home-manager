{
  config,
  lib,
  pkgs,
  ...
}:

let
  fixture = import ./fixture.nix { inherit config lib pkgs; };
  applicationPath = "/Applications/External Browser.app";
in
{
  imports = [
    (fixture.expectRequest {
      inherit (fixture) source;
      destination = applicationPath;
    })
  ];

  targets.darwin = {
    copyApps.enable = false;
    linkApps.enable = false;
    defaultBrowser = {
      inherit applicationPath;
      package = fixture.browser;
    };
  };
}
