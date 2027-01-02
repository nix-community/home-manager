{
  programs = {
    git.enable = true;
    omnidiff = {
      enable = true;
      git = {
        enable = true;
        mode = "external";
      };
    };
  };

  nmt.script = ''
    assertFileExists home-files/.config/git/config
    assertFileContains home-files/.config/git/config '[diff]'
    assertFileContains home-files/.config/git/config 'external = "@omnidiff@/bin/omnidiff"'

    # External mode should NOT configure difftool
    assertFileNotRegex home-files/.config/git/config 'tool = "omnidiff"'
    assertFileNotRegex home-files/.config/git/config '\[difftool "omnidiff"\]'
  '';
}
