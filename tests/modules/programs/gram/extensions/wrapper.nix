{ pkgs, ... }:

let
  inherit (pkgs) writeScriptBin writeTextDir;
in

{
  programs.gram = {
    enable = true;
    package = writeScriptBin "gram" "";
    extensionPackages = [
      (writeTextDir "share/gram/extensions/foo/.keep" "")
      (writeTextDir "share/zed/extensions/bar/.keep" "")
      (writeTextDir "baz/extension.toml" "")
    ];
  };

  nmt.script = ''
    assertFileContains home-path/bin/gram \
      'export GRAM_SYSTEM_EXTENSIONS_DIR'

    extensionsDir=$(sed -n "s/^export GRAM_SYSTEM_EXTENSIONS_DIR='\(.*\)'$/\1/p" "$TESTED/home-path/bin/gram")

    assertFileExists "$extensionsDir/foo/.keep"
    assertFileExists "$extensionsDir/bar/.keep"
    assertFileExists "$extensionsDir/baz/extension.toml"
  '';
}
