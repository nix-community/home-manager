{ realPkgs, ... }:

{
  programs = {
    direnv = {
      enable = true;
      package = realPkgs.direnv;
      nix-direnv.enable = false;
    };
    zsh.enable = true;
  };

  nmt.script = ''
    assertFileExists home-files/.zshrc
    assertFileContains home-files/.zshrc \
      'if [[ -n ''${DIRENV_EXE_PATH-} ]]; then'
    assertFileRegex home-files/.zshrc \
      '^  source /nix/store/[^/]*-direnv-hook\.zsh$'
    assertFileRegex home-files/.zshrc \
      'eval "\$(/nix/store/[^/]*/bin/direnv hook zsh)"'

    direnvHook=$(
      grep -o '/nix/store/[^ ]*-direnv-hook\.zsh' "$TESTED/home-files/.zshrc"
    )
    assertFileExists "$direnvHook"
    assertFileContains "$direnvHook" '_direnv_hook() {'
    assertFileContains "$direnvHook" \
      "vars=\"\$(\$'${realPkgs.direnv}/bin/direnv' export zsh)\""
  '';
}
