{
  config,
  lib,
  pkgs,
}:

let
  home = config.home.homeDirectory;
  requestFile = "Library/Application Support/Home Manager/default-browser.json";
  bundle = "Test Browser (Beta).app";
  browser = config.lib.test.mkStubPackage {
    name = "test-browser";
    extraAttrs.meta.mainDarwinApp = bundle;
    buildScript = ''
      mkdir -p "$out/Applications/${bundle}"
    '';
  };
in
{
  inherit browser requestFile;
  source = "${lib.getOutput "out" browser}/Applications/${bundle}";
  installedAt = directory: "${home}/${directory}/${bundle}";

  expectRequest =
    {
      destination,
      source ? null,
      after ? [ ],
    }:
    let
      expected = pkgs.writeText "expected-default-browser.json" (
        builtins.toJSON { inherit destination source; }
      );
      request = config.home.file."${home}/${requestFile}".source;
      activation = config.home.activation.defaultBrowserReady;
    in
    {
      assertions = [
        {
          assertion = lib.all (step: builtins.elem step activation.after) (
            [
              "installPackages"
              "linkGeneration"
            ]
            ++ after
          );
          message = "The default browser check must run after the browser is installed.";
        }
        {
          assertion = builtins.elem request.drvPath (
            builtins.attrNames (builtins.getContext activation.data)
          );
          message = "The default browser check must reference the same manifest it installs.";
        }
      ];

      nmt.script = ''
        assertFileContent ${lib.escapeShellArg "home-files/${requestFile}"} ${expected}
      '';
    };
}
