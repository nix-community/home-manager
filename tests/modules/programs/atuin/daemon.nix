{ config, ... }:

{
  programs.atuin = {
    enable = true;
    package = config.lib.test.mkStubPackage {
      name = "atuin";
      version = "18.24.0";
    };
    daemon.enable = true;
    themes.unrelated.theme.name = "Unrelated";
  };

  nmt.script = ''
    configFile=home-files/.config/atuin/config.toml

    assertFileExists "$configFile"
    assertFileRegex "$configFile" '^enabled = true$'
    assertFileRegex "$configFile" '^systemd_socket = false$'
    assertFileNotRegex "$configFile" '^socket_path ='

    assertFileContent \
      "$(normalizeStorePaths LaunchAgentRestartTriggers/org.nix-community.home.atuin-daemon.json)" \
      ${./expected-restart-triggers.json}
  '';
}
