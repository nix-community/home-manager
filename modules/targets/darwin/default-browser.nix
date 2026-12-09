{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.targets.darwin.defaultBrowser;
  inherit (cfg) package applicationPath;
  inherit (config.home) homeDirectory;
  inherit (config.targets.darwin) copyApps linkApps;

  inferPath = applicationPath == null;
  appName = package.meta.mainDarwinApp or null;
  validAppName = builtins.isString appName && builtins.match "[^/]+[.]app" appName != null;
  installer =
    if copyApps.enable then
      copyApps
    else if linkApps.enable then
      linkApps
    else
      null;

  # Older Nixpkgs releases support the metadata without providing this helper.
  getDarwinApp = lib.getDarwinApp' or (pkg: name: "${lib.getOutput "out" pkg}/Applications/${name}");

  request = pkgs.writeText "home-manager-default-browser.json" (
    builtins.toJSON {
      source = if validAppName then getDarwinApp package appName else null;
      destination =
        if inferPath && validAppName && installer != null then
          "${homeDirectory}/${installer.directory}/${appName}"
        else
          applicationPath;
    }
  );

  worker = pkgs.callPackage ./default-browser-package.nix { };
  support = "${homeDirectory}/Library/Application Support/Home Manager";
  activeRequest = "${support}/default-browser.json";
  stateDirectory = "${support}/default-browser";

in
{
  options.targets.darwin.defaultBrowser = {
    package = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = null;
      description = ''
        Package supplying the browser. For an inferred destination, install
        this package through the enabled Home Manager app installer. The
        package's `meta.mainDarwinApp` supplies the bundle filename.
      '';
    };
    applicationPath = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/Applications/Firefox.app";
      description = ''
        Absolute path to the installed browser. Overrides the destination
        inferred from the package and Home Manager app installer.

        The browser helper uses the macOS deployment target of the selected
        Nixpkgs platform.
      '';
    };
  };

  config = lib.mkIf (package != null || applicationPath != null) {
    assertions = [
      (lib.hm.assertions.assertPlatform "targets.darwin.defaultBrowser" pkgs lib.platforms.darwin)
      {
        assertion = package == null || validAppName;
        message = "targets.darwin.defaultBrowser.package must provide a top-level .app name in meta.mainDarwinApp. For an app without metadata, set applicationPath by itself.";
      }
      {
        assertion =
          inferPath || (lib.hasPrefix "/" applicationPath && lib.hasSuffix ".app" applicationPath);
        message = "targets.darwin.defaultBrowser.applicationPath must be an absolute .app path.";
      }
      {
        assertion = !inferPath || installer != null;
        message = "targets.darwin.defaultBrowser requires copyApps, linkApps, or an explicit applicationPath.";
      }
      {
        assertion =
          !inferPath
          || lib.any (
            installed: toString (lib.getOutput "out" installed) == toString (lib.getOutput "out" package)
          ) config.home.packages;
        message = "targets.darwin.defaultBrowser.package must be in home.packages when inferring its installed path.";
      }
    ];

    home.file.${activeRequest}.source = request;
    home.activation.defaultBrowserReady =
      lib.hm.dag.entryAfter
        (
          [
            "linkGeneration"
            "installPackages"
          ]
          ++ lib.optional copyApps.enable "copyApps"
        )
        ''
          run mkdir -p -m 700 ${lib.escapeShellArg stateDirectory}
          if ! run ${
            lib.escapeShellArgs [
              (lib.getExe worker)
              "--dispatch"
              (getDarwinApp worker worker.meta.mainDarwinApp)
              activeRequest
              stateDirectory
              request
            ]
          }; then
            warnEcho "Could not start the macOS default browser check"
          fi
        '';
  };
}
