{ pkgs, ... }:
let
  starshipPackage =
    pkgs.runCommand "starship-test-package"
      {
        passthru.jsonschema = {
          config = ./config-schema.json;
        };
      }
      ''
        mkdir -p "$out/share/starship/presets"
        cat > "$out/share/starship/presets/nerd-font-symbols.toml" <<'EOF'
        format = "$all"
        [directory]
        style = "blue"
        EOF
      '';

  palettePresetDir = pkgs.runCommand "starship-palette-presets" { } ''
    mkdir -p "$out"
    cat > "$out/mocha.toml" <<'EOF'
    [palettes.catppuccin_mocha]
    base = "#1e1e2e"
    EOF
  '';

  derivationPreset = pkgs.writeText "starship-extra-preset.toml" ''
    insert_bell = true
  '';
in
{
  imports = [ ./starship-stubs.nix ];

  programs.starship = {
    enable = true;
    package = starshipPackage;
    presets = [
      "nerd-font-symbols"
      ./custom-preset.toml
      "${palettePresetDir}/mocha.toml"
      derivationPreset
    ];
    settings = {
      add_newline = false;
      palette = "catppuccin_mocha";
      scan_timeout = 10;
    };
    validateFiles.config = true;
  };

  nmt.script = ''
    assertFileExists home-files/.config/starship.toml
    assertFileContains home-files/.config/starship.toml 'format = "$all"'
    assertFileContains home-files/.config/starship.toml 'style = "cyan"'
    assertFileContains home-files/.config/starship.toml 'palette = "catppuccin_mocha"'
    assertFileContains home-files/.config/starship.toml 'base = "#1e1e2e"'
    assertFileContains home-files/.config/starship.toml "insert_bell = true"
    assertFileContains home-files/.config/starship.toml "add_newline = false"
    assertFileContains home-files/.config/starship.toml "scan_timeout = 10"
  '';
}
