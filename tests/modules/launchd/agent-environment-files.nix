{
  launchd.agents = {
    env-inline = {
      enable = true;
      environmentFiles = [
        "/run/secrets/env-inline.env"
        "-/Users/test user/.config/env-inline/optional.env"
      ];
      config.ProgramArguments = [
        "/some/command"
        "--flag"
      ];
    };
    env-launcher = {
      enable = true;
      waitForNixStore = false;
      environmentFiles = [ "-/run/secrets/env-launcher.env" ];
      config.ProgramArguments = [ "/some/command" ];
    };
  };

  nmt.script = ''
    serviceFile=LaunchAgents/org.nix-community.home.env-inline.plist
    assertFileExists $serviceFile
    assertFileContains "$(normalizeStorePaths "$serviceFile")" \
      "<string>/bin/wait4path /nix/store &amp;&amp; exec @execline@/bin/envfile /run/secrets/env-inline.env @execline@/bin/envfile -I &apos;/Users/test user/.config/env-inline/optional.env&apos; /bin/sh /nix/store/00000000000000000000000000000000-launchd-certificate-environment /some/command --flag</string>"

    serviceFile=LaunchAgents/org.nix-community.home.env-launcher.plist
    assertFileExists $serviceFile
    launcher=$(sed -n 's|.*<string>\(/nix/store/[^<]*/bin/env-launcher\)</string>.*|\1|p' \
      "$(_abs $serviceFile)")
    assertFileContains "$(normalizeStorePaths "$launcher")" \
      'exec @execline@/bin/envfile -I /run/secrets/env-launcher.env /bin/sh /nix/store/00000000000000000000000000000000-launchd-certificate-environment /some/command'
  '';
}
