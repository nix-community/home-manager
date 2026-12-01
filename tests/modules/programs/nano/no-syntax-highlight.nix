{
  config = {
    programs.nano = {
      enable = true;
      syntaxHighlight = false;
    };

    nmt.script = ''
      assertPathNotExists home-files/.nanorc
    '';
  };
}
