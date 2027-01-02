{
  imports = [ ./common.nix ];

  nmt.script = ''
    agent=LaunchAgents/org.nix-community.home.lakefs-sync.plist
    assertFileExists $agent
    assertFileContent $(normalizeStorePaths $agent) ${./expected-agent.plist}
  '';
}
