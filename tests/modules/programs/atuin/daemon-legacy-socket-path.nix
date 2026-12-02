{ config, ... }:

{
  programs.atuin = {
    enable = true;
    package = config.lib.test.mkStubPackage {
      name = "atuin";
      version = "18.23.0";
    };
    daemon.enable = true;
  };

  nmt.script = ''
    configFile=home-files/.config/atuin/config.toml

    assertFileExists "$configFile"
    assertFileRegex "$configFile" '^enabled = true$'
    assertFileRegex "$configFile" '^socket_path = "/home/hm-user/.local/share/atuin/daemon.sock"$'
    assertFileRegex "$configFile" '^systemd_socket = false$'
  '';
}
