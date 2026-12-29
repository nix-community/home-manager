{
  config,
  pkgs,
  ...
}:
let
  settingsFile =
    if pkgs.stdenv.hostPlatform.isDarwin then
      "home-files/Library/Application Support/me.paolino.zapfast/settings.json"
    else
      "home-files/.config/zapfast/settings.json";
in
{
  programs.zapfast = {
    enable = true;
    package = null;
    settings = {
      theme = "dark";
      notifications = true;
      message_sound = "none";
      mention_sound = "none";
    };
  };

  nmt.script =
    assert !(config.home.activation ? zapfastMutableSettings);
    assert config.home.activation.zapfastImmutableSettings.before == [ "linkGeneration" ];
    assert config.home.activation.zapfastImmutableSettings.after == [ "writeBoundary" ];
    ''
      assertFileContent "${settingsFile}" ${./settings.json}
    '';
}
