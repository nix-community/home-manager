{
  default-browser-invalid-path = {
    targets.darwin.defaultBrowser.applicationPath = "Applications/Browser.app";
    test.asserts.assertions.expected = [
      "targets.darwin.defaultBrowser.applicationPath must be an absolute .app path."
    ];
  };

  default-browser-missing-app-metadata = { config, ... }: {
    home.packages = [ config.targets.darwin.defaultBrowser.package ];
    targets.darwin.defaultBrowser.package = config.lib.test.mkStubPackage { };
    test.asserts.assertions.expected = [
      "targets.darwin.defaultBrowser.package must provide a top-level .app name in meta.mainDarwinApp. For an app without metadata, set applicationPath by itself."
    ];
  };

  default-browser-missing-installer =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      inherit (import ./fixture.nix { inherit config lib pkgs; }) browser;
    in
    {
      home.packages = [ browser ];
      targets.darwin = {
        copyApps.enable = false;
        linkApps.enable = false;
        defaultBrowser.package = browser;
      };
      test.asserts.assertions.expected = [
        "targets.darwin.defaultBrowser requires copyApps, linkApps, or an explicit applicationPath."
      ];
    };

  default-browser-package-not-installed =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      targets.darwin.defaultBrowser.package = (import ./fixture.nix { inherit config lib pkgs; }).browser;
      test.asserts.assertions.expected = [
        "targets.darwin.defaultBrowser.package must be in home.packages when inferring its installed path."
      ];
    };
}
