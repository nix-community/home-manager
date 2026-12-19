{ lib, realPkgs, ... }:

let
  darwin = ../../../../modules/targets/darwin;
  src = darwin + "/default-browser";
  testSources = realPkgs.linkFarm "default-browser-offer-test-sources" {
    "Package.swift" = src + "/Package.swift";
    "browser-offer.swift" = src + "/browser-offer.swift";
    "browser-state.swift" = src + "/browser-state.swift";
    "offer.swift" = ./offer.swift;
  };
  # Use the helper's SwiftPM build with a portable entry point for the tests.
  offerTests = (realPkgs.callPackage (darwin + "/default-browser-package.nix") { }).overrideAttrs {
    name = "default-browser-offer-tests";
    src = testSources;
  };
in
{
  nmt.script = ''
    ${lib.getExe offerTests}
  '';
}
