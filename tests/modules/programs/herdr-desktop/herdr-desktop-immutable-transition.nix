{ config, lib, ... }:
let
  cleanup = config.home.activation.herdrDesktopImmutableSettings;
  settings = config.xdg.configFile."herdr-app/settings.json";
in
{
  programs.herdr.core.enable = false;

  programs.herdr.desktop = {
    enable = true;
    package = null;
    settings.telemetry = false;
  };

  assertions = [
    {
      assertion = cleanup.after == [ "writeBoundary" ] && cleanup.before == [ "linkGeneration" ];
      message = "Herdr Desktop cleanup must run between writeBoundary and linkGeneration.";
    }
    {
      assertion =
        lib.hasInfix ''"$HOME"/.config/herdr-app/settings.json'' cleanup.data
        && lib.hasInfix (builtins.unsafeDiscardStringContext (toString settings.source)) cleanup.data;
      message = "Herdr Desktop cleanup must use the configured settings target and source.";
    }
  ];
}
