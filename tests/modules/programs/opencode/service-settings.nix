{
  config,
  lib,
  pkgs,
  ...
}:
let
  activation = config.home.activation.opencodeServiceSettings;
in
{
  programs.opencode = {
    enable = true;

    service = {
      enable = true;
      passwordFile = "/@TMPDIR@/secrets/password";
      environmentFile = "/@TMPDIR@/secrets/environment";
      settings = {
        hostname = "127.0.0.1";
        port = 4096;
        cors = [ "https://example.com" ];
        env = {
          DECLARED = "yes";
          SHARED = "declared";
        };
      };
    };
  };

  assertions = [
    {
      assertion = activation.after == [ "linkGeneration" ];
      message = "The service configuration must be merged after linkGeneration.";
    }
    {
      assertion = lib.hasInfix ''"$chmod" 600 -- "$service_path"'' activation.data;
      message = "An existing service configuration must be private before the merge.";
    }
    {
      assertion = lib.hasInfix "Skipping the OpenCode service configuration" activation.data;
      message = "Missing secret files must skip the service configuration.";
    }
  ];

  nmt.script = ''
    assertPathNotExists home-files/.config/opencode/service.json

    settings="$(grep -m1 -o '/nix/store/[^ ]*-opencode-service-settings.json' "$TESTED/activate")" \
      || fail "Missing opencode-service-settings.json in activation"
    assertFileContent "$settings" ${./service-settings-expected.json}

    filter="$(grep -m1 -o '/nix/store/[^ ]*-opencode-service-static.jq' "$TESTED/activate")" \
      || fail "Missing opencode-service-static.jq in activation"

    jaq=${lib.escapeShellArg (lib.getExe pkgs.jaq)}

    "$jaq" -nS \
      --slurpfile base ${./service-static-base.json} \
      --rawfile environment ${./service-static-env} \
      --rawfile password ${./service-static-password} \
      -f "$filter" > static.json
    assertFileContent "$PWD/static.json" ${./service-static-expected.json}

    if "$jaq" -nS \
      --slurpfile base ${./service-static-base.json} \
      --rawfile environment ${./service-static-bad-env} \
      --rawfile password ${./service-static-password} \
      -f "$filter" > /dev/null 2> bad-env-error; then
      fail "A malformed environment line must fail"
    fi
    assertFileContent "$PWD/bad-env-error" ${./service-static-bad-env-error}

    if "$jaq" -nS \
      --slurpfile base ${./service-static-base.json} \
      --rawfile environment ${./service-static-env} \
      --rawfile password ${./service-static-empty-password} \
      -f "$filter" > /dev/null 2> empty-password-error; then
      fail "An empty password must fail"
    fi
    assertFileContent "$PWD/empty-password-error" ${./service-static-empty-password-error}
  '';
}
