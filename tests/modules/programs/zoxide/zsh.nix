{ realPkgs, ... }:

{
  programs = {
    zoxide = {
      enable = true;
      package = realPkgs.zoxide;
    };
    zsh.enable = true;
  };

  nmt.script = ''
    assertFileExists home-files/.zshrc
    assertFileContains home-files/.zshrc \
      'if [[ ''${_ZO_ECHO-} == 1 || ''${_ZO_RESOLVE_SYMLINKS-} == 1 ]]; then'
    assertFileContains home-files/.zshrc \
      'eval "$(${realPkgs.zoxide}/bin/zoxide init zsh )"'
    assertFileRegex home-files/.zshrc \
      '^  source /nix/store/[^/]*-zoxide-init\.zsh$'

    zoxideInit=$(
      grep -o '/nix/store/[^ ]*-zoxide-init\.zsh' "$TESTED/home-files/.zshrc"
    )
    assertFileExists "$zoxideInit"
    assertFileContains "$zoxideInit" 'function z() {'
    assertFileContains "$zoxideInit" '\builtin pwd -L'
    assertFileNotRegex "$zoxideInit" '__zoxide_cd.*&& __zoxide_pwd'
  '';
}
