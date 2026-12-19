{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (pkgs.stdenv.hostPlatform) isDarwin;

  cfg = config.programs.htop;

  hasScreens = cfg.screens != [ ];

  # Top-level keys that htop (Settings.c) treats as legacy screen settings.
  # When config_reader_min_version is absent or <= 2, reading any of them
  # makes htop add its default Main and I/O screens.
  legacyScreenKeys = [
    "all_branches_collapsed"
    "fields"
    "sort_direction"
    "sort_key"
    "tree_sort_direction"
    "tree_sort_key"
    "tree_view"
    "tree_view_always_by_pid"
  ];

  usedLegacyScreenKeys = lib.filter (k: cfg.settings ? ${k}) legacyScreenKeys;

  configReaderMinVersion = cfg.settings.config_reader_min_version or 0;

  formatOption =
    n: v:
    let
      v' = if lib.isBool v then (if v then "1" else "0") else toString v;
    in
    "${n}=${v'}";

  formatMeters = side: meters: {
    "${side}_meters" = lib.concatMap (lib.mapAttrsToList (x: _: x)) meters;
    "${side}_meter_modes" = lib.concatMap (lib.mapAttrsToList (_: y: y)) meters;
  };
  leftMeters = formatMeters "left";
  rightMeters = formatMeters "right";

  fields = {
    PID = 0;
    COMM = 1;
    STATE = 2;
    PPID = 3;
    PGRP = 4;
    SESSION = 5;
    TTY = 6;
    TTY_NR = 6;
    TPGID = 7;
    MINFLT = 9;
    CMINFLT = 10;
    MAJFLT = 11;
    CMAJFLT = 12;
    UTIME = 13;
    STIME = 14;
    CUTIME = 15;
    CSTIME = 16;
    PRIORITY = 17;
    NICE = 18;
    STARTTIME = 20;
    PROCESSOR = 37;
    M_VIRT = 38;
    M_SIZE = 38;
    M_RESIDENT = 39;
    M_SHARE = 40;
    M_TRS = 41;
    M_DRS = 42;
    M_LRS = 43;
    M_DT = 44;
    ST_UID = 45;
    PERCENT_CPU = 46;
    PERCENT_MEM = 47;
    USER = 48;
    TIME = 49;
    NLWP = 50;
    TGID = 51;
    PERCENT_NORM_CPU = 52;
    ELAPSED = 53;
    SCHEDULERPOLICY = 54;
    CTID = 99;
    VPID = 100;
    RCHAR = 102;
    VXID = 102;
    WCHAR = 103;
    SYSCR = 104;
    SYSCW = 105;
    RBYTES = 106;
    WBYTES = 107;
    CNCLWB = 108;
    IO_READ_RATE = 109;
    IO_WRITE_RATE = 110;
    IO_RATE = 111;
    CGROUP = 112;
    OOM = 113;
    IO_PRIORITY = 114;
    M_PSS = 118;
    M_SWAP = 119;
    M_PSSWP = 120;
    CTXT = 121;
    SECATTR = 122;
    PROC_COMM = 123;
    PROC_EXE = 124;
    CWD = 125;
    AUTOGROUP_ID = 126;
    AUTOGROUP_NICE = 127;
    CCGROUP = 128;
    CONTAINER = 129;
    M_PRIV = 130;
    GPU_TIME = 131;
    GPU_PERCENT = 132;
    ISCONTAINER = 133;
  };

  defaultFields = with fields; [
    PID
    USER
    PRIORITY
    NICE
    M_SIZE
    M_RESIDENT
    M_SHARE
    STATE
    PERCENT_CPU
    PERCENT_MEM
    TIME
    COMM
  ];

  modes = {
    Bar = 1;
    Text = 2;
    Graph = 3;
    LED = 4;
  };

  # Utilities for constructing meters
  meter = mode: name: { ${name} = mode; };
  bar = meter modes.Bar;
  text = meter modes.Text;
  graph = meter modes.Graph;
  led = meter modes.LED;
  blank = text "Blank";

  # Value type shared by `settings` and the free-form keys of each screen.
  settingsValueType =
    with lib.types;
    oneOf [
      bool
      int
      str
      (listOf (oneOf [
        int
        str
      ]))
    ];

  screenType = lib.types.submodule {
    freeformType = lib.types.attrsOf settingsValueType;
    options = {
      name = lib.mkOption {
        type = lib.types.str;
        description = "Name that shows on the screen tab.";
      };
      fields = lib.mkOption {
        type = with lib.types; either str (listOf str);
        example = "PID USER M_VIRT STATE PERCENT_CPU PERCENT_MEM TIME Command";
        description = "Fields to show in the screen.";
      };
    };
  };
in
{
  meta.maintainers = [ lib.hm.maintainers.bjpbakker ];

  options.programs.htop = {
    enable = lib.mkEnableOption "htop";

    settings = lib.mkOption {
      type = lib.types.attrsOf settingsValueType;
      default = { };
      example = lib.literalExpression ''
        {
          color_scheme = 6;
          cpu_count_from_one = 0;
          delay = 15;
          fields = with config.lib.htop.fields; [
            PID
            USER
            PRIORITY
            NICE
            M_SIZE
            M_RESIDENT
            M_SHARE
            STATE
            PERCENT_CPU
            PERCENT_MEM
            TIME
            COMM
          ];
          highlight_base_name = 1;
          highlight_megabytes = 1;
          highlight_threads = 1;
        } // (with config.lib.htop; leftMeters [
          (bar "AllCPUs2")
          (bar "Memory")
          (bar "Swap")
          (text "Zram")
        ]) // (with config.lib.htop; rightMeters [
          (text "Tasks")
          (text "LoadAverage")
          (text "Uptime")
          (text "Systemd")
        ]);
      '';
      description = ''
        Configuration options to add to
        {file}`$XDG_CONFIG_HOME/htop/htoprc`.

        When {option}`programs.htop.screens` is used, do not set the legacy
        top-level screen options (`all_branches_collapsed`, `fields`,
        `sort_direction`, `sort_key`, `tree_sort_direction`, `tree_sort_key`,
        `tree_view` and `tree_view_always_by_pid`) here unless
        `config_reader_min_version` is set to 3 or higher. Otherwise htop adds
        its default screens in front of the configured ones. Set them in the
        matching entry of {option}`programs.htop.screens` instead.
      '';
    };

    screens = lib.mkOption {
      type = lib.types.listOf screenType;
      default = [ ];
      example = lib.literalExpression ''
        [
          {
            name = "Main";
            fields = "PID USER PRIORITY NICE M_VIRT M_RESIDENT M_SHARE STATE PERCENT_CPU PERCENT_MEM TIME Command";
            sort_key = "PERCENT_MEM";
          }
          {
            name = "I/O";
            fields = "PID STATE STARTTIME M_RESIDENT COMM EXE USER IO_PRIORITY IO_RATE IO_READ_RATE IO_WRITE_RATE";
            sort_key = "IO_RATE";
          }
        ]
      '';
      description = ''
        Screen definitions for htop, in the order they appear as tabs.
        Each entry is written as a `screen:<name>=<fields>` line in
        {file}`$XDG_CONFIG_HOME/htop/htoprc`, followed by every other
        attribute as a `.<key>=<value>` line.

        When any screens are defined, `settings.screen_tabs` defaults to
        `true` so the tabs are shown, and the default global `fields`
        setting is no longer written. Set `settings.screen_tabs = false`
        to disable the tabs.
      '';
    };

    package = lib.mkPackageOption pkgs "htop" { };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion =
          !hasScreens
          || usedLegacyScreenKeys == [ ]
          || (lib.isInt configReaderMinVersion && configReaderMinVersion >= 3);
        message =
          "programs.htop.settings contains legacy top-level screen options "
          + "(${lib.concatStringsSep ", " usedLegacyScreenKeys}) that make htop add its "
          + "default Main and I/O screens in front of programs.htop.screens. Move them "
          + "into the matching entry of programs.htop.screens, or set "
          + "programs.htop.settings.config_reader_min_version = 3.";
      }
    ];

    lib.htop = {
      inherit
        fields
        defaultFields
        modes
        leftMeters
        rightMeters
        bar
        text
        graph
        led
        blank
        ;
    };

    home.packages = [ cfg.package ];

    xdg.configFile."htop" =
      let
        defaults = {
          fields = if isDarwin then lib.remove fields.M_SHARE defaultFields else defaultFields;
        };

        # Written first, so that htop sees them before any option that
        # depends on them. In particular config_reader_min_version must
        # precede the legacy screen keys, which sort ahead of it
        # alphabetically.
        before =
          lib.optionalAttrs (cfg.settings ? config_reader_min_version) {
            inherit (cfg.settings) config_reader_min_version;
          }
          // lib.optionalAttrs (cfg.settings ? header_layout) {
            inherit (cfg.settings) header_layout;
          };

        settings =
          (lib.optionalAttrs (!hasScreens) defaults)
          // (lib.optionalAttrs hasScreens { screen_tabs = true; })
          // (removeAttrs cfg.settings (lib.attrNames before));

        formatOptions = lib.mapAttrsToList formatOption;

        formatScreen =
          screen:
          [ (formatOption "screen:${screen.name}" screen.fields) ]
          ++ lib.mapAttrsToList (k: formatOption ".${k}") (
            removeAttrs screen [
              "name"
              "fields"
            ]
          );

        screenLines = lib.concatMap formatScreen cfg.screens;
      in
      lib.mkIf (cfg.settings != { } || hasScreens) {
        source = pkgs.writeTextDir "htoprc" (
          lib.concatStringsSep "\n" (formatOptions before ++ formatOptions settings ++ screenLines) + "\n"
        );
      };
  };
}
