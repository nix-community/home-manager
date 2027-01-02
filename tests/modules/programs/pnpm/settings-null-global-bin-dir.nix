{
  programs.pnpm = {
    enable = true;
    pnpmHome = "/home/hm-user/.pnpm";
    settings.globalBinDir = null;
  };

  nmt.script = ''
    assertFileContains home-path/etc/profile.d/hm-session-vars.sh \
      'export PATH="/home/hm-user/.pnpm/bin''${PATH:+:}$PATH"'
  '';
}
