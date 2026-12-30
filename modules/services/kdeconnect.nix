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
  validId = id: builtins.match "[a-zA-Z0-9_-]+" id != null;

  # Plugins use QSettings rather than KConfig. Quote strings so commas
  # don't start a list, and double a leading @ to escape Qt's type marker.
  pluginFormat = pkgs.formats.ini {
    mkKeyValue = lib.generators.mkKeyValueDefault {
      mkValueString =
        value:
        builtins.toJSON (if builtins.isString value && lib.hasPrefix "@" value then "@${value}" else value);
    } "=";
  };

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

    options.pluginSettings = mkOption {
      type = types.attrsOf pluginFormat.type;
      default = { };
      example.kdeconnect_clipboard.General.autoShare = false;
      description = ''
        Settings for individual plugins, keyed by their full plugin ID.
        Use the `General` section for top-level QSettings keys.
        Configuring a plugin does not enable it.

        Each non-empty entry makes
        {file}`$XDG_CONFIG_HOME/kdeconnect/<id>/<plugin>/config` read-only.
        For example, `kdeconnect_sendnotifications` still forwards notifications
        but cannot remember newly discovered applications across restarts.
        Do not include secrets.
      '';
    };
  };

  pluginIds = lib.concatMap (device: lib.attrNames device.pluginSettings) (
    lib.attrValues cfg.devices
  );

  deviceFiles = lib.concatMapAttrs (
    id: device:
    lib.optionalAttrs (device.settings != { }) {
      ${id} = iniFormat.generate "kdeconnect-${id}.ini" device.settings;
    }
    // lib.mapAttrs' (
      plugin: settings:
      lib.nameValuePair "${id}/${plugin}" (pluginFormat.generate "${plugin}-${id}.ini" settings)
    ) (lib.filterAttrs (plugin: settings: validId plugin && settings != { }) device.pluginSettings)
  ) (lib.filterAttrs (id: _: validId id) cfg.devices);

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
          assertion = lib.all validId (lib.attrNames cfg.devices);
          message = "KDE Connect device IDs may only contain letters, digits, underscores and hyphens.";
        }
        {
          assertion = lib.all validId pluginIds;
          message = "KDE Connect plugin IDs may only contain letters, digits, underscores and hyphens.";
        }
        {
          assertion = !(lib.elem "config" pluginIds);
          message = "KDE Connect reserves 'config' for the device settings file.";
        }
      ];

      home.packages = [ cfg.package ];
      xdg.configFile = lib.mapAttrs' (
        path: source: lib.nameValuePair "kdeconnect/${path}/config" { inherit source; }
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
