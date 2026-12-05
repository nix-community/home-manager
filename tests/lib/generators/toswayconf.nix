{ lib, ... }:
let
  inherit (lib.hm.generators) toSwayConf;

  testData = {
    a_before = "value";

    bar = {
      position = "top";
      colors = {
        background = "#000000";
        focused_workspace = "#000000 #000000 #ffba08";
      };
    };

    exec = [
      "waybar"
      "mako"
    ];

    gaps.inner = 10;

    include = [
      "/etc/sway/config.d/*"
      "~/.config/sway/local"
    ];

    mode.resize.bindsym = {
      h = "resize shrink width 10px";
      return = "mode default";
    };

    nested_list.items = [
      "one"
      "two"
    ];

    output."*" = {
      scale = 1.5;
    };

    set = {
      "$mod" = "Mod4";
      "$term" = "foot";
    };

    z_after = "last";
  };
in
{
  assertions = [
    {
      assertion = toSwayConf { } == "";
      message = "Empty attribute set must produce empty string.";
    }
    {
      assertion =
        toSwayConf {
          z = "1";
          include = "/etc/sway/config";
        } == "include  /etc/sway/config\n\nz  1\n";
      message = "String include must appear before other settings.";
    }
    {
      assertion = toSwayConf { wall = ./toswayconf.nix; } == "wall  ${toString ./toswayconf.nix}\n";
      message = "Path values must render via toString.";
    }
    {
      assertion =
        lib.all (input: !(builtins.tryEval (builtins.stringLength (toSwayConf input))).success)
          [
            { bad = true; }
            { nested.bad = false; }
            { bad = null; }
            { bad = x: x; }
            { bad = { }; }
          ];
      message = "Unsupported values must be rejected.";
    }
  ];

  home.file."toswayconf-result.txt".text = toSwayConf testData;

  nmt.script = ''
    assertFileContent \
      home-files/toswayconf-result.txt \
      ${./toswayconf-result.txt}
  '';
}
