{
  config,
  lib,
  pkgs,
  ...
}:

let
  fixture = import ./fixture.nix { inherit config lib pkgs; };
in
{
  assertions = [
    {
      assertion = !(config.home.activation ? defaultBrowserReady);
      message = "Browser activation must be absent when no default browser is configured.";
    }
  ];

  nmt.script = ''
    assertPathNotExists ${lib.escapeShellArg "home-files/${fixture.requestFile}"}
  '';
}
