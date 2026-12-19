{ lib, pkgs, ... }:
{
  imports = [ ./common.nix ];

  nmt.script = ''
    config=home-files/.config/lakefs-sync/config.json
    assertFileExists $config
    assertFileContent $(normalizeStorePaths $config) ${./expected-config.json}

    filters=$(${lib.getExe pkgs.jq} -r '.folders[] | select(.name == "Projects") | .filters' $TESTED/$config)
    assertFileContent "$filters" ${./expected-projects.filters}
  '';
}
