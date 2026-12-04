{
  config,
  lib,
  pkgs,
  realPkgs,
  ...
}:
let
  configDir = if config.home.preferXdgDirectories then ".config/codex" else ".codex";
  cacheDir = "${configDir}/plugins/cache/home-manager";
  cleanup = config.home.activation.cleanCodexPluginCache;
  derivedPlugin = realPkgs.runCommand "codex-derived-cleanup-plugin" { } ''
    mkdir -p "$out/plugin/.codex-plugin"
    echo '{"name":"manifest-plugin","version":"1.2.3"}' > "$out/plugin/.codex-plugin/plugin.json"
  '';
  activation = pkgs.writeShellScript "clean-codex-plugin-cache" ''
    set -euo pipefail
    ${config.lib.bash.initHomeManagerLib}
    ${cleanup.data}
  '';
in
{
  programs.codex = {
    enable = true;
    package = null;
    plugins = [
      ./sample-plugin
      "${derivedPlugin}/plugin"
    ];
  };

  nmt.script = ''
    set -euo pipefail
    export HOME="$(mktemp -d)"
    cache="$HOME"/${lib.escapeShellArg cacheDir}
    plugins=(sample-plugin/1.0.0 manifest-plugin/1.2.3)

    for plugin in "''${plugins[@]}" undeclared/9.9.9; do
      mkdir -p "$cache/$plugin"
      printf '%s\n' 'cached plugin' > "$cache/$plugin/sentinel"
    done

    # DRY_RUN is enabled by its presence, including an empty value.
    for dryRun in 1 ""; do
      DRY_RUN="$dryRun" ${activation} > "$TMPDIR/dry-run-output"
      for plugin in "''${plugins[@]}"; do
        assertFileContains "$cache/$plugin/sentinel" 'cached plugin'
        assertFileContains "$TMPDIR/dry-run-output" ${lib.escapeShellArg cacheDir}/"$plugin"
      done
      assertFileContains "$cache/undeclared/9.9.9/sentinel" 'cached plugin'
    done

    env -u DRY_RUN ${activation}
    for plugin in "''${plugins[@]}"; do
      assertPathNotExists "$cache/$plugin"
    done
    assertFileContains "$cache/undeclared/9.9.9/sentinel" 'cached plugin'

    # Cleanup must preserve managed symlinks and their targets.
    mkdir -p "$HOME/plugin-target"
    printf '%s\n' 'symlink target' > "$HOME/plugin-target/sentinel"
    for plugin in "''${plugins[@]}"; do
      ln -s "$HOME/plugin-target" "$cache/$plugin"
    done
    env -u DRY_RUN ${activation}
    for plugin in "''${plugins[@]}"; do
      assertLinkExists "$cache/$plugin"
    done
    assertFileContains "$HOME/plugin-target/sentinel" 'symlink target'
    assertFileContains "$cache/undeclared/9.9.9/sentinel" 'cached plugin'

    test ${lib.boolToString (lib.elem "writeBoundary" cleanup.after)} = true \
      || fail "Codex plugin cleanup must run after writeBoundary"
    test ${lib.boolToString (lib.elem "linkGeneration" cleanup.before)} = true \
      || fail "Codex plugin cleanup must run before linkGeneration"
  '';
}
