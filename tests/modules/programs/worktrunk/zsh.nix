{ realPkgs, ... }:

{
  programs = {
    worktrunk = {
      enable = true;
      package = realPkgs.worktrunk;
    };
    zsh.enable = true;
  };

  nmt.script = ''
    assertFileExists home-files/.zshrc
    assertFileNotRegex home-files/.zshrc 'config shell init zsh'
    assertFileRegex home-files/.zshrc \
      '^source /nix/store/[^/]*-worktrunk-init\.zsh$'

    worktrunkInit=$(
      grep -o '/nix/store/[^ ]*-worktrunk-init\.zsh' "$TESTED/home-files/.zshrc"
    )
    assertFileExists "$worktrunkInit"
    assertFileContains "$worktrunkInit" 'if command -v wt >/dev/null 2>&1'
    assertFileContains "$worktrunkInit" 'wt() {'
  '';
}
