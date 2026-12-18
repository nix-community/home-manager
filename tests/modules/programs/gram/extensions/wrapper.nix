{ pkgs, ... }:

let
  inherit (pkgs) writeScriptBin writeTextDir;

  rootExtension = writeTextDir "extension.toml" ''
    id = "root-extension"
    name = "Root Extension"
    version = "1.0.0"
    schema_version = 1
  '';
  rootExtensionName = baseNameOf (toString rootExtension);
in

{
  programs.gram = {
    enable = true;
    package = writeScriptBin "gram" "";
    extensionPackages = [
      (writeTextDir "share/gram/extensions/foo/.keep" "")
      (writeTextDir "share/zed/extensions/bar/.keep" "")
      rootExtension
    ];
  };

  nmt.script = ''
    assertFileContains home-path/bin/gram \
      'export GRAM_SYSTEM_EXTENSIONS_DIR'

    extensionsDir=$(sed -n "s/^export GRAM_SYSTEM_EXTENSIONS_DIR='\(.*\)'$/\1/p" "$TESTED/home-path/bin/gram")

    assertLinkExists "$extensionsDir/foo"
    assertFileExists "$extensionsDir/foo/.keep"
    assertLinkExists "$extensionsDir/bar"
    assertFileExists "$extensionsDir/bar/.keep"
    assertLinkPointsTo "$extensionsDir/${rootExtensionName}" ${rootExtension}
    assertFileExists "$extensionsDir/${rootExtensionName}/extension.toml"
  '';
}
