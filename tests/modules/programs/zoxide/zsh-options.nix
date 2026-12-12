{
  programs = {
    zoxide = {
      enable = true;
      options = [
        "--cmd"
        "\${ZOXIDE_CMD:-j}"
      ];
    };
    zsh.enable = true;
  };

  nmt.script = ''
    assertFileExists home-files/.zshrc
    assertFileContains home-files/.zshrc \
      'eval "$(@zoxide@/bin/zoxide init zsh --cmd ''${ZOXIDE_CMD:-j})"'
    assertFileNotRegex home-files/.zshrc 'zoxide-init\.zsh'
    assertFileNotRegex home-files/.zshrc '_ZO_ECHO'
  '';
}
