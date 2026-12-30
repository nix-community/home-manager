{
  programs = {
    git.enable = true;
    omnidiff = {
      enable = true;
      git = {
        enable = true;
        mode = "both";
      };
    };
  };

  nmt.script = ''
    assertFileExists home-files/.config/git/config
    assertFileContains home-files/.config/git/config '[diff]'
    assertFileContains home-files/.config/git/config 'external = "@omnidiff@/bin/omnidiff"'
    assertFileContains home-files/.config/git/config 'tool = "omnidiff"'
    assertFileContains home-files/.config/git/config '[difftool]'
    assertFileContains home-files/.config/git/config 'prompt = false'
    assertFileContains home-files/.config/git/config '[difftool "omnidiff"]'
    assertFileContains home-files/.config/git/config 'cmd = "@omnidiff@/bin/omnidiff -- \"$LOCAL\" \"$REMOTE\""'
  '';
}
