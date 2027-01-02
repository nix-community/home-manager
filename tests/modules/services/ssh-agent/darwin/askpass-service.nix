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

    vars=home-path/etc/profile.d/hm-session-vars.sh
    assertFileContains $vars 'export SSH_ASKPASS="/dev/null"'
    (
      set +u
      unset __HM_SESS_VARS_SOURCED SSH_CONNECTION
      . "$TESTED/$vars"
      [ "$SSH_ASKPASS_REQUIRE" = force ]
    ) || fail "Expected SSH_ASKPASS_REQUIRE=force in a local session"
    (
      set +u
      unset __HM_SESS_VARS_SOURCED
      SSH_CONNECTION=x
      . "$TESTED/$vars"
      [ "$SSH_ASKPASS_REQUIRE" = prefer ]
    ) || fail "Expected SSH_ASKPASS_REQUIRE=prefer over SSH"
  '';
}
