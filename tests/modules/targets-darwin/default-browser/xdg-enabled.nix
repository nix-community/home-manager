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
  imports = [ (fixture.expectRequest { destination = applicationPath; }) ];

  xdg = {
    enable = true;
    configHome = "${config.home.homeDirectory}/custom-config";
    stateHome = "${config.home.homeDirectory}/custom-state";
  };
  targets.darwin = {
    copyApps.enable = false;
    linkApps.enable = false;
    defaultBrowser = { inherit applicationPath; };
  };
}
