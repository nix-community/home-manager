{
  withPackage ? false,
}:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  activation = config.home.activation.karabinerElementsMutableSettings;
in
{
  programs.karabiner-elements = {
    enable = true;
    mutableSettings = true;
    package = lib.mkIf (!withPackage) null;
    settings = {
      profiles = [
        {
          name = "Default profile";
          selected = true;
          virtual_hid_keyboard = {
            keyboard_type_v2 = "ansi";
          };
        }
      ];
    };
  };

  xdg.configHome = "${config.home.homeDirectory}/custom-config";

  assertions = [
    {
      assertion = activation.after == [ "linkGeneration" ] && activation.before == [ ];
      message = "Mutable Karabiner-Elements settings must run after linkGeneration.";
    }
    {
      assertion = lib.hasInfix "display_path=${lib.escapeShellArg "/home/hm-user/custom-config/karabiner/karabiner.json"}\n" activation.data;
      message = "Mutable Karabiner-Elements settings must merge into the configured XDG destination.";
    }
    {
      assertion = !(config.xdg.configFile ? "herdr/config.toml");
      message = "Mutable Karabiner-Elements settings must not be owned by xdg.configFile.";
    }
    {
      assertion = !(config.home.activation ? herdrImmutableSettings);
      message = "Mutable Karabiner-Elements settings must not register immutable cleanup.";
    }
    {
      assertion = lib.elem pkgs.karabiner-elements config.home.packages == withPackage;
      message = "Karabiner-Elements must only be installed when a package is configured.";
    }
  ];

  test.asserts.warnings.expected = [ ];

  nmt.script = ''
    config_file=$TESTED/home-files/custom-config/karabiner/karabiner.json
    assertPathNotExists $config_file

    settings="$(grep -m1 -o '/nix/store/[^ ]*-karabiner.json' "$TESTED/activate")" \
      || fail "Missing karabiner-config.json input"
    assertFileContent "$settings" ${./basic-configuration.json}
  '';
}
