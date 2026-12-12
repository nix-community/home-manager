{ lib, realPkgs, ... }:

{
  programs = {
    atuin = {
      enable = true;
      package = realPkgs.atuin;
      settings = {
        tmux = {
          enabled = true;
          width = "92%";
          height = "80%";
        };
        bind_ctrl_r = false;
        # This path is only available once the interactive session sets the variable.
        data_dir = "\${ATUIN_RUNTIME_DIR:-/dev/null}/atuin";
      };
    };
    fish.enable = true;
  };

  # Needed to avoid error with dummy fish package.
  xdg.dataFile."fish/home-manager/generated_completions".source = lib.mkForce (
    builtins.toFile "empty" ""
  );

  nmt.script = ''
    assertFileExists home-files/.config/fish/config.fish
    assertFileRegex \
      home-files/.config/fish/config.fish \
      'source /nix/store/[^/]*-atuin-fish-config\.fish'
    assertFileNotRegex home-files/.config/fish/config.fish 'atuin init fish'

    atuinFishConfig=$(
      sed -n 's|^[[:space:]]*source \(/nix/store/[^ ]*-atuin-fish-config\.fish\).*|\1|p' \
        "$TESTED/home-files/.config/fish/config.fish" | head -n1
    )
    assertFileExists "$atuinFishConfig"
    assertFileContains "$atuinFishConfig" "set -gx ATUIN_TMUX_POPUP_WIDTH '92%'"
    assertFileContains "$atuinFishConfig" "set -gx ATUIN_TMUX_POPUP_HEIGHT '80%'"
    assertFileNotRegex "$atuinFishConfig" 'set -gx ATUIN_TMUX_POPUP false'
    assertFileNotRegex "$atuinFishConfig" 'bind ctrl-r _atuin_search'
    assertFileContains "$atuinFishConfig" 'bind up _atuin_bind_up'
    assertFileContains home-files/.config/atuin/config.toml \
      'data_dir = "''${ATUIN_RUNTIME_DIR:-/dev/null}/atuin"'
  '';
}
