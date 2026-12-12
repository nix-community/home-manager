{
  programs.nano = {
    enable = true;
    syntaxHighlight = true;
    package = null;
  };

  test.asserts.assertions.expected = [
    "programs.nano.syntaxHighlight requires programs.nano.package to provide xyntax highlighting config files."
  ];
}
