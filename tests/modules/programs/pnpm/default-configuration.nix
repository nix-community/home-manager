{
  programs.pnpm.enable = true;

  nmt.script = ''
    hmSessVars=home-path/etc/profile.d/hm-session-vars.sh

    assertPathNotExists home-files/.config/pnpm/config.yaml
    assertPathNotExists home-files/Library/Preferences/pnpm/config.yaml

    assertFileExists $hmSessVars
    assertFileNotRegex $hmSessVars PNPM_CONFIG_HOME
    assertFileContains $hmSessVars \
      'export PNPM_HOME="/home/hm-user/.local/share/pnpm"'
    assertFileContains $hmSessVars \
      'export PATH="/home/hm-user/.local/share/pnpm/bin''${PATH:+:}$PATH"'
  '';
}
