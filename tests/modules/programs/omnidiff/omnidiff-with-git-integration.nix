{
  programs = {
    delta = {
      enable = true;
      enableGitIntegration = true;
    };
    git.enable = true;
    omnidiff = {
      enable = true;
      git.enable = true;
    };
  };

  nmt.script = ''
    assertFileExists home-files/.config/git/config
    assertFileContains home-files/.config/git/config '[diff]'
    assertFileContains home-files/.config/git/config 'tool = "omnidiff"'
    assertFileContains home-files/.config/git/config '[difftool]'
    assertFileContains home-files/.config/git/config 'prompt = false'
    assertFileContains home-files/.config/git/config '[difftool "omnidiff"]'
    assertFileContains home-files/.config/git/config 'cmd = "@omnidiff@/bin/omnidiff -- \"$LOCAL\" \"$REMOTE\""'
    # Should work alongside a Git pager (in this case, delta)
    assertFileContains home-files/.config/git/config '[pager]'

    # Default mode is "difftool", so diff.external should NOT be set
    assertFileNotRegex home-files/.config/git/config 'external = .*/bin/omnidiff'
  '';
}
