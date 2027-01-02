{ realPkgs, ... }:

let
  sessionVars = "home-path/etc/profile.d/hm-session-vars.sh";
  environmentConf = "home-files/.config/environment.d/10-home-manager.conf";

  expectedFallback = realPkgs.writeText "expected-fontconfig-fallback" ''
    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
    <fontconfig>
      <include ignore_missing="yes">${realPkgs.fontconfig.out}/etc/fonts/fonts.conf</include>
      <include ignore_missing="yes">${realPkgs.fontconfig.out}/etc/fonts/conf.d</include>
    </fontconfig>
  '';
in
{
  fonts.fontconfig.enable = true;

  # Check the generated wrapper against the real fontconfig package paths.
  test.unstubs = [ (_self: _super: { inherit (realPkgs) fontconfig; }) ];

  nmt.script = ''
    assertFileExists ${sessionVars}
    grep -qF 'export FONTCONFIG_PATH="''${FONTCONFIG_PATH:-/etc/fonts:' \
      "$TESTED/${sessionVars}"
    grep -qF -- '-hm-fontconfig-fallback/etc/fonts}"' \
      "$TESTED/${sessionVars}"

    fontconfigRoot=$(sed -n \
      's|^export FONTCONFIG_PATH=".*\(/nix/store/[^"]*-hm-fontconfig-fallback/etc/fonts\)}"$|\1|p' \
      "$TESTED/${sessionVars}")
    test -n "$fontconfigRoot"
    assertFileContent "$fontconfigRoot/fonts.conf" ${expectedFallback}

    (
      unset FONTCONFIG_PATH __HM_SESS_VARS_SOURCED
      . "$TESTED/${sessionVars}"
      test "$FONTCONFIG_PATH" = "/etc/fonts:$fontconfigRoot"
    )
    (
      export FONTCONFIG_PATH=/custom-fontconfig-path
      unset __HM_SESS_VARS_SOURCED
      . "$TESTED/${sessionVars}"
      test "$FONTCONFIG_PATH" = /custom-fontconfig-path
    )

    assertFileExists ${environmentConf}
    grep -qF 'FONTCONFIG_PATH=''${FONTCONFIG_PATH:-/etc/fonts:' \
      "$TESTED/${environmentConf}"
    grep -qF -- '-hm-fontconfig-fallback/etc/fonts}' \
      "$TESTED/${environmentConf}"
  '';
}
