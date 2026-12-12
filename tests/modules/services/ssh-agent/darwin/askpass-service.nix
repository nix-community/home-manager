{ config, ... }:

{
  services.ssh-agent = {
    enable = true;
    askpassword = {
      enable = true;
      program = "/dev/null";
    };
    package = config.lib.test.mkStubPackage { outPath = "@openssh@"; };
  };

  nmt.script = ''
    assertFileContent \
      "$(normalizeStorePaths LaunchAgents/org.nix-community.home.ssh-agent.plist)" \
      ${./askpass-service-expected.plist}
  '';
}
