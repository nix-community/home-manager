{
  programs = {
    git.enable = true;
    jujutsu.enable = true;
    omnidiff.enable = true;
  };

  test.stubs.omnidiff = {
    buildScript = "mkdir -p $out/bin; touch $out/bin/omnidiff";
    outPath = null;
  };

  nmt.script = ''
    assertFileExists home-path/bin/omnidiff

    # Git config should NOT contain omnidiff configuration since git.enable is false by default
    assertFileExists home-files/.config/git/config
    assertFileNotRegex home-files/.config/git/config 'external = .*/bin/omnidiff'
    assertFileNotRegex home-files/.config/git/config 'tool = "omnidiff"'
    assertFileNotRegex home-files/.config/git/config '\[difftool "omnidiff"\]'

    # Jujutsu config should NOT exist since jujutsu.enable is false by default
    assertPathNotExists home-files/.config/jj/config.toml
  '';
}
