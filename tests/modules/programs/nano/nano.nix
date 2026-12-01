{
  programs.nano = {
    enable = true;
    extraConfig = "test";
  };

  nmt.script = ''
    assertFileContent home-files/.nanorc \
    ${builtins.toFile "nano-expected-nanorc" ''
      # load syntax highlighting files
      include "@nano@/share/nano/*.nanorc"
      include "@nano@/share/nano/extra/*.nanorc"
      test''}
  '';
}
