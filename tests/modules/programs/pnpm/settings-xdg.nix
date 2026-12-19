{
  programs.pnpm = {
    enable = true;
    settings.saveExact = true;
  };

  xdg.enable = true;

  nmt.script = ''
    assertFileExists home-files/.config/pnpm/config.yaml
    assertFileContains home-path/etc/profile.d/hm-session-vars.sh \
      'export PNPM_CONFIG_HOME="/home/hm-user/.config/pnpm"'
    assertPathNotExists home-files/Library/Preferences/pnpm/config.yaml
  '';
}
