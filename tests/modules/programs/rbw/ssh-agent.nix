{ config, pkgs, ... }:

{
  programs.bash.enable = true;
  programs.fish.enable = true;
  programs.nushell.enable = true;
  programs.zsh.enable = true;

  programs.rbw = {
    enable = true;
    package = config.lib.test.mkStubPackage {
      name = "rbw";
      outPath = "@rbw@";
    };
    ssh-agent = {
      enabled = true;
      profile = "work";
    };
  };

  nmt.script =
    let
      socketPath = "rbw-work/ssh-agent-socket";
    in
    ''
      assertFileContains \
        home-files/.profile \
        'export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/${socketPath}"'
      assertFileContains \
        home-files/.config/fish/config.fish \
        'set -x SSH_AUTH_SOCK "$XDG_RUNTIME_DIR/${socketPath}"'
      assertFileContains \
        home-files/.config/nushell/config.nu \
        '$env.SSH_AUTH_SOCK = $"($env.XDG_RUNTIME_DIR)/${socketPath}"'
      assertFileContains \
        home-files/.zshenv \
        'export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/${socketPath}"'
    ''
    + (pkgs.lib.optionalString pkgs.stdenv.hostPlatform.isLinux ''
      serviceFile=home-files/.config/systemd/user/rbw-work-agent.service
      assertFileExists "$serviceFile"
      assertFileContains "$serviceFile" 'Description=Unofficial Bitwarden CLI Agent (Profile work)'
      assertFileContains "$serviceFile" 'Documentation=man:rbw-agent(1)'
      assertFileContains "$serviceFile" 'ExecStart=@rbw@/bin/rbw-agent --no-daemonize'
      assertFileContains "$serviceFile" 'Environment=RBW_PROFILE=work'
      assertFileContains "$serviceFile" 'Restart=on-failure'
      assertFileContains "$serviceFile" 'WantedBy=graphical-session.target'
    '');
}
