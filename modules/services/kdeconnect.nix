{
  config,
  lib,
  pkgs,
  ...
}:
let

  cfg = config.services.kdeconnect;
  inherit (lib) mkOption types;

  iniFormat = pkgs.formats.ini { };
  validDeviceId = id: builtins.match "[a-zA-Z0-9_-]+" id != null;

  deviceType = types.submodule {
    options.settings = mkOption {
      inherit (iniFormat) type;
      default = { };
      example.Plugins.kdeconnect_clipboardEnabled = false;
      description = ''
        Settings for {file}`$XDG_CONFIG_HOME/kdeconnect/<id>/config`.
        When non-empty, Home Manager manages the entire file as read-only.
        Plugins not listed in the `Plugins` group use their KDE Connect defaults.
      '';
    };
  };

  deviceFiles = lib.mapAttrs (id: device: iniFormat.generate "kdeconnect-${id}.ini" device.settings) (
    lib.filterAttrs (id: device: validDeviceId id && device.settings != { }) cfg.devices
  );

in
{
  meta.maintainers = [ lib.maintainers.assembledev ];

  options = {
    services.kdeconnect = {
      enable = lib.mkEnableOption "KDE connect";
      package = lib.mkPackageOption pkgs.kdePackages "kdeconnect-kde" {
        pkgsText = "pkgs.kdePackages";
      };

      indicator = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether to enable kdeconnect-indicator service.";
      };

      devices = mkOption {
        type = types.attrsOf deviceType;
        default = { };
        example."0123456789abcdef0123456789abcdef".settings.Plugins.kdeconnect_shareEnabled = false;
        description = ''
          Per-device preferences keyed by the device ID shown by
          {command}`kdeconnect-cli --list-devices`. KDE Connect still
          handles pairing and credentials.
        '';
      };
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      assertions = [
        (lib.hm.assertions.assertPlatform "services.kdeconnect" pkgs lib.platforms.linux)
        {
          assertion = lib.all validDeviceId (lib.attrNames cfg.devices);
          message = "KDE Connect device IDs may only contain letters, digits, underscores and hyphens.";
        }
      ];

      home.packages = [ cfg.package ];
      xdg.configFile = lib.mapAttrs' (
        id: source: lib.nameValuePair "kdeconnect/${id}/config" { inherit source; }
      ) deviceFiles;

      systemd.user.services.kdeconnect = {
        Unit = {
          Description = "Adds communication between your desktop and your smartphone";
          After = [ "graphical-session.target" ];
          PartOf = [ "graphical-session.target" ];
          X-Restart-Triggers = lib.attrValues deviceFiles;
        };

        Install = {
          WantedBy = [ "graphical-session.target" ];
        };

        Service = {
          ExecStart = "${cfg.package}/bin/kdeconnectd";
          Restart = "on-abort";
        };
      };
    })

    (lib.mkIf cfg.indicator {
      assertions = [
        (lib.hm.assertions.assertPlatform "services.kdeconnect" pkgs lib.platforms.linux)
      ];

      systemd.user.services.kdeconnect-indicator = {
        Unit = {
          Description = "kdeconnect-indicator";
          After = [
            "graphical-session.target"
            "tray.target"
          ];
          PartOf = [ "graphical-session.target" ];
          Requires = [ "tray.target" ];
        };

        Install = {
          WantedBy = [ "graphical-session.target" ];
        };

        Service = {
          ExecStart = "${cfg.package}/bin/kdeconnect-indicator";
          Restart = "on-abort";
        };
      };
    })
  ];
}
