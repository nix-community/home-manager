{
  config,
  lib,
  pkgs,
  realPkgs,
  ...
}:

let
  inherit (pkgs.stdenv.hostPlatform) isLinux;
  dataHome = "${config.home.homeDirectory}/Hex data";
  activation = config.home.activation.anomalyHexSettings;
  applySettings = realPkgs.writeShellScript "activate-hex-settings" ''
    run() {
      if [[ -z "''${DRY_RUN:-}" ]]; then
        "$@"
      fi
    }

    warnEcho() {
      echo "$@" >&2
      exit 1
    }

    ${activation.data}
  '';
in
{
  xdg.dataHome = dataHome;

  programs.anomaly-hex = {
    enable = true;
    package = realPkgs.writeShellScriptBin "hex" ''
      set -eu
      [[ $# == 3 && $1 == settings && $2 == apply ]]
      ${lib.optionalString isLinux ''
        [[ "$HEX_APPLICATION_SUPPORT_DIR" == ${lib.escapeShellArg "${dataHome}/hex"} ]]
      ''}
      ${lib.optionalString (!isLinux) ''
        [[ ! -v HEX_APPLICATION_SUPPORT_DIR ]]
      ''}
      cp "$3" "$TMPDIR/applied.json"
    '';
    settings = {
      "meetings.enabled" = true;
      sound_effect_volume = 0.4;
    };
  };

  assertions = [
    {
      assertion = lib.all (entry: lib.elem entry activation.after) [
        "writeBoundary"
        "reloadSystemd"
      ];
      message = "Hex settings must apply after the write boundary and service reload.";
    }
  ];

  nmt.script = ''
    unset HEX_APPLICATION_SUPPORT_DIR
    export TMPDIR

    DRY_RUN=1 ${applySettings}
    assertPathNotExists "$TMPDIR/applied.json"

    ${applySettings}
    assertFileContent "$TMPDIR/applied.json" ${
      (pkgs.formats.json { }).generate "expected.json" {
        "meetings.enabled" = true;
        sound_effect_volume = 0.4;
      }
    }
  '';
}
