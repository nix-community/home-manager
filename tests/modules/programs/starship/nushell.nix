{
  config,
  lib,
  realPkgs,
  ...
}:

# Only the build-time path can be tested natively: the runtime generation
# fallback is for platforms whose starship binary Nixpkgs has no emulator for,
# which needs a cross evaluation to reproduce.
let
  # Just the activation snippet that removes the integration file written by
  # older versions, so that the test does not run the entire activation.
  legacyCleanup = realPkgs.writeShellScript "activate-starship-nushell-legacy" ''
    set -euo pipefail
    ${config.lib.bash.initHomeManagerLib}
    ${lib.concatMapStringsSep "\n" (entry: entry.data) (
      lib.filter (
        entry: entry.name == "starshipNushellLegacyInit"
      ) (lib.hm.dag.topoSort config.home.activation).result
    )}
  '';

  # Nushell does not consult `XDG_DATA_HOME` on Darwin.
  legacySubpath =
    if realPkgs.stdenv.hostPlatform.isDarwin then
      "Library/Application Support/nushell/vendor/autoload/starship.nu"
    else
      ".local/share/nushell/vendor/autoload/starship.nu";
in
{
  programs = {
    nushell.enable = true;
    starship.enable = true;
  };

  _module.args.pkgs = lib.mkForce realPkgs;

  home.homeDirectory = lib.mkForce "/@TMPDIR@/hm-user";

  nmt.script = ''
    set -eu
    configNu="$TESTED/home-files/.config/nushell/config.nu"
    assertFileExists "$configNu"
    assertFileRegex "$configNu" \
      'source /nix/store/[^ ]*-starship-nushell-config.nu'
    # Nothing is generated or removed on shell start anymore.
    assertFileNotRegex "$configNu" 'save -f'
    assertFileNotRegex "$configNu" 'rm -f'

    integration="$(grep -o '/nix/store/[^ ]*-starship-nushell-config.nu' "$configNu")" \
      || fail "starship Nushell integration file is missing"
    assertFileContains "$integration" 'STARSHIP_SHELL = "nu"'
    assertFileContains "$integration" '${lib.getExe realPkgs.starship} prompt'

    export HOME="$TMPDIR/hm-user"
    legacy="$HOME/${legacySubpath}"
    sed "s|/@TMPDIR@|$TMPDIR|g" ${legacyCleanup} > "$TMPDIR/activate"
    chmod +x "$TMPDIR/activate"
    mkdir -p "$(dirname "$legacy")"

    # A starship Nushell integration that this module did not generate is left
    # alone.
    printf 'export-env { $env.PROMPT_COMMAND = { "mine" } }\n' > "$legacy"
    "$TMPDIR/activate"
    test -f "$legacy"

    # The integration that older versions generated on every shell start is
    # removed, so that it is not autoloaded on top of the one above.
    printf 'export-env { $env.PROMPT_COMMAND = { ^/nix/store/xxx-starship/bin/starship prompt } }\n' > "$legacy"
    "$TMPDIR/activate"
    test ! -e "$legacy"
  '';
}
