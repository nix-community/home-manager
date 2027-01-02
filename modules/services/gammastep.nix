{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkIf mkOption types;

  cfg = config.services.gammastep;
  settingsFormat = pkgs.formats.ini { };
  configFilePath = "gammastep/config.ini";
in
{
  meta.maintainers = [
    lib.maintainers.rycee
    lib.maintainers.thiagokokada
  ];

  imports = [
    (lib.mkRemovedOptionModule [
      "services"
      "gammastep"
      "extraOptions"
    ] "All Gammastep configuration is now available through services.gammastep.settings instead.")
  ]
  ++
    map
      (
        time:
        lib.mkRemovedOptionModule [
          "services"
          "gammastep"
          "brightness"
          time
        ] "Use `services.gammastep.settings.general.brightness-${time}` instead."
      )
      [
        "day"
        "night"
      ];

  options.services.gammastep = {
    enable = lib.mkEnableOption "Gammastep";

    dawnTime = mkOption {
      type = types.nullOr types.str;
      default = null;
      example = "6:00-7:45";
      description = ''
        Set the time interval of dawn manually.
        The times must be specified as HH:MM in 24-hour format.
      '';
    };

    duskTime = mkOption {
      type = types.nullOr types.str;
      default = null;
      example = "18:35-20:15";
      description = ''
        Set the time interval of dusk manually.
        The times must be specified as HH:MM in 24-hour format.
      '';
    };

    latitude = mkOption {
      type = types.nullOr (types.either types.str types.float);
      default = null;
      description = ''
        Your current latitude, between `-90.0` and
        `90.0`. Must be provided along with
        longitude.
      '';
    };

    longitude = mkOption {
      type = types.nullOr (types.either types.str types.float);
      default = null;
      description = ''
        Your current longitude, between `-180.0` and
        `180.0`. Must be provided along with
        latitude.
      '';
    };

    provider = mkOption {
      type = types.enum [
        "manual"
        "geoclue2"
      ];
      default = "manual";
      description = ''
        The location provider to use for determining your location. If set to
        `manual` you must also provide latitude/longitude.
        If set to `geoclue2`, you must also enable the global
        geoclue2 service.
      '';
    };

    temperature = {
      day = mkOption {
        type = types.int;
        default = 5500;
        description = ''
          Colour temperature to use during the day, between
          `1000` and `25000` K.
        '';
      };

      night = mkOption {
        type = types.int;
        default = 3700;
        description = ''
          Colour temperature to use at night, between
          `1000` and `25000` K.
        '';
      };
    };

    package = mkOption {
      type = types.package;
      default = pkgs.gammastep;
      defaultText = lib.literalExpression "pkgs.gammastep";
      description = ''
        Gammastep derivation to use.
      '';
    };

    enableVerboseLogging = lib.mkEnableOption "verbose service logging";

    tray = mkOption {
      type = types.bool;
      default = false;
      example = true;
      description = ''
        Start the gammastep-indicator tray applet.
      '';
    };

    settings = mkOption {
      type = types.submodule { freeformType = settingsFormat.type; };
      default = { };
      example = {
        general = {
          adjustment-method = "randr";
        };
        randr = {
          screen = 0;
        };
      };
      description = ''
        The configuration to pass to Gammastep.
        Available options for Gammastep described in
        {manpage}`gammastep(1)`.
      '';
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      (lib.hm.assertions.assertPlatform "services.gammastep" pkgs lib.platforms.linux)

      {
        assertion =
          (cfg.settings ? general.dawn-time || cfg.settings ? general.dusk-time)
          || cfg.settings.general.location-provider == "geoclue2"
          || (
            cfg.settings.general.location-provider == "manual"
            && (cfg.settings ? manual.lat || cfg.settings ? manual.lon)
          );
        message = ''
          In order for Gammastep to know the time of action, you need to set one of
            - services.gammastep.provider = "geoclue2" for automatically inferring your location
              (you also need to enable Geoclue2 service separately)
            - services.gammastep.longitude and .latitude for specifying your location manually
            - services.gammastep.dawnTime and .duskTime for specifying the times manually
        '';
      }
    ];

    services.gammastep.settings = {
      # https://gitlab.com/chinstrap/gammastep/-/commit/1608ed61154cc652b087e85c4ce6125643e76e2f
      general = {
        temp-day = cfg.temperature.day;
        temp-night = cfg.temperature.night;
        location-provider = cfg.provider;
        dawn-time = mkIf (cfg.dawnTime != null) cfg.dawnTime;
        dusk-time = mkIf (cfg.duskTime != null) cfg.duskTime;
      };
      manual = mkIf (cfg.provider == "manual") {
        lat = mkIf (cfg.latitude != null) (toString cfg.latitude);
        lon = mkIf (cfg.longitude != null) (toString cfg.longitude);
      };
    };

    xdg.configFile.${configFilePath}.source = settingsFormat.generate configFilePath cfg.settings;

    home.packages = [ cfg.package ];

    systemd.user.services.gammastep = {
      Unit =
        let
          geoclueAgentService = lib.optional (cfg.provider == "geoclue2") "geoclue-agent.service";
        in
        {
          Description = "Gammastep colour temperature adjuster";
          Documentation = "https://gitlab.com/chinstrap/gammastep/";
          After = [
            "graphical-session.target"
          ]
          ++ (lib.optional cfg.tray "tray.target")
          ++ geoclueAgentService;
          Wants = geoclueAgentService;
          Requires = mkIf cfg.tray "tray.target";
          PartOf = [ "graphical-session.target" ];
        };

      Install = {
        WantedBy = [ "graphical-session.target" ];
      };

      Service = {
        ExecStart =
          let
            command = if cfg.tray then "gammastep-indicator" else "gammastep";
            configFullPath = config.xdg.configHome + "/${configFilePath}";
          in
          "${cfg.package}/bin/${command} "
          + lib.cli.toCommandLineShellGNU { } {
            v = cfg.enableVerboseLogging;
            c = configFullPath;
          };
        RestartSec = 3;
        Restart = "on-failure";
      };
    };
  };
}
