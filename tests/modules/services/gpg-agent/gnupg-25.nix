{ config, pkgs, ... }:

let
  inherit (pkgs.stdenv.hostPlatform) isDarwin;
in
{
  services.gpg-agent.enable = true;
  programs.gpg = {
    enable = true;
    package = config.lib.test.mkStubPackage {
      outPath = "@gpg@";
      version = "2.5.3";
    };
  };

  nmt.script =
    if isDarwin then
      ''
        serviceFile=LaunchAgents/org.nix-community.home.gpg-agent.plist
        assertFileExists "$serviceFile"
        assertFileContains "$serviceFile" "@gpg@/bin/gpg-agent --deprecated-supervised"
      ''
    else
      ''
        serviceFile=home-files/.config/systemd/user/gpg-agent.service
        assertFileExists "$serviceFile"
        assertFileContains "$serviceFile" "ExecStart=@gpg@/bin/gpg-agent --deprecated-supervised"
      '';
}
