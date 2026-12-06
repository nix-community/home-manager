let
  expectedAlias = "alias jjlr 'jj log -r \\'all()\\''";
in
{
  programs.fish = {
    enable = true;

    shellAliases = {
      jjlr = "jj log -r 'all()'";
      ls = "pls";
    };
  };

  nmt = {
    description = "fish aliases use fish escaping for literal apostrophes";
    script = ''
      assertFileContains home-files/.config/fish/config.fish \
        "${expectedAlias}"
      assertFileContains home-files/.config/fish/config.fish \
        "alias ls pls"
    '';
  };
}
