{
  lib,
  stdenv,
  swift,
  swiftpm,
  writeText,
}:

let
  info = {
    CFBundleExecutable = "home-manager-default-browser";
    CFBundleIdentifier = "org.nix-community.home.default-browser";
    CFBundleName = "Home Manager Default Browser";
    CFBundlePackageType = "APPL";
    LSUIElement = true;
  };
  executable = info.CFBundleExecutable;
  bundleName = "${info.CFBundleName}.app";
  infoPlist = writeText "Info.plist" (lib.generators.toPlist { escape = true; } info);
in
stdenv.mkDerivation {
  name = executable;

  src = ./default-browser;

  strictDeps = true;
  nativeBuildInputs = [
    swift
    swiftpm
  ];

  env.MACOSX_DEPLOYMENT_TARGET = stdenv.hostPlatform.darwinMinVersion;
  swiftpmFlags = [
    "-Xswiftc"
    "-warnings-as-errors"
  ];

  installPhase = ''
    runHook preInstall

    bundle="Applications/${bundleName}"
    install -Dm644 ${infoPlist} "$out/$bundle/Contents/Info.plist"
    binPath="$(swiftpmBinPath)"
    install -Dm755 "$binPath/${executable}" "$out/$bundle/Contents/MacOS/${executable}"
    mkdir -p "$out/bin"
    ln -s "../$bundle/Contents/MacOS/${executable}" "$out/bin/${executable}"

    runHook postInstall
  '';

  meta = {
    description = "Home Manager activation helper for the macOS default browser";
    license = lib.licenses.mit;
    platforms = lib.platforms.darwin;
    mainProgram = executable;
    mainDarwinApp = bundleName;
  };
}
