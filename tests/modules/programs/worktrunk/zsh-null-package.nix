{
  programs = {
    worktrunk = {
      enable = true;
      package = null;
    };
    zsh.enable = true;
  };

  nmt.script = ''
    assertFileExists home-files/.zshrc
    assertFileNotRegex home-files/.zshrc 'worktrunk'
  '';
}
