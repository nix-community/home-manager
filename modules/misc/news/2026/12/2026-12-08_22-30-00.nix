{ config, pkgs, ... }:
{
  time = "2026-12-08T22:30:00+00:00";
  condition =
    pkgs.stdenv.hostPlatform.isDarwin
    && config.targets.darwin.defaultBrowser.package == null
    && config.targets.darwin.defaultBrowser.applicationPath == null;
  message = ''
    The new `targets.darwin.defaultBrowser` options request a default web
    browser in the graphical macOS session. Set the browser package for
    Home Manager app installations, or set its absolute installed
    application path for other installers. macOS may ask for confirmation.
  '';
}
