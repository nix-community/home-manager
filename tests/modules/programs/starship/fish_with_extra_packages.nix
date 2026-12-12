{
  lib,
  pkgs,
  realPkgs,
  ...
}:

{
  programs = {
    fish.enable = true;

    starship = {
      enable = true;
      package = realPkgs.starship;
      extraPackages = [ (pkgs.writeShellScriptBin "starship-extra" "") ];
    };
  };

  # Needed to avoid error with dummy fish package.
  xdg.dataFile."fish/home-manager/generated_completions".source = lib.mkForce (
    builtins.toFile "empty" ""
  );

  nmt.script = ''
    starshipFishConfig=$(
      sed -n 's|^[[:space:]]*source \(/nix/store/[^ ]*-starship-fish-config\.fish\).*|\1|p' \
        "$TESTED/home-files/.config/fish/config.fish" | head -n1
    )
    assertFileExists "$starshipFishConfig"
    assertFileContains "$starshipFishConfig" 'function fish_prompt'
    assertFileRegex "$starshipFishConfig" \
      '/nix/store/[^/]*-starship-wrapped-[^/]*/bin/starship prompt '
    assertFileNotRegex "$starshipFishConfig" '${realPkgs.starship}/bin/starship'
  '';
}
