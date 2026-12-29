{
  config,
  lib,
  pkgs,
  ...
}:
let

  cfg = config.services.kdeconnect;
  inherit (lib) mkOption types;

  nameType = types.strMatching "[a-zA-Z0-9_-]+";

  deviceType = types.submodule {
    options = {
      enabledPlugins = mkOption {
        type = types.nullOr (types.listOf nameType);
        default = null;
        example = [
          "clipboard"
          "share"
        ];
        description = ''
          Enable only these plugins, using names without the `kdeconnect_`
          prefix. An empty list disables all plugins. Leave this unset to
          manage plugin selection in KDE Connect.

          Home Manager makes the device's plugin selection read-only.
          Plugins added to the package later are disabled unless listed.
        '';
      };
    };
  };

  # KDE Connect uses each plugin's default when its key is missing.
  # Discover the packaged plugins at build time so we can disable the rest.
  pluginConfig =
    plugins:
    pkgs.runCommand "kdeconnect-plugins.ini" { } ''
      cd ${cfg.package}/${pkgs.qt6.qtbase.qtPluginPrefix}/kdeconnect
      shopt -s failglob
      declare -A enabled
      for name in ${lib.escapeShellArgs plugins}; do
        file="kdeconnect_$name.so"
        if [[ ! -f "$file" ]]; then
          echo "Unknown KDE Connect plugin: $name" >&2
          exit 1
        fi
        enabled[$file]=true
      done

      echo '[Plugins]' > "$out"
      for file in kdeconnect_*.so; do
        echo "''${file%.so}Enabled=''${enabled[$file]:-false}" >> "$out"
      done
    '';

  deviceFiles = lib.concatMapAttrs (
    id: device:
    lib.optionalAttrs (device.enabledPlugins != null) {
      "kdeconnect/${id}/config".source = pluginConfig device.enabledPlugins;
    }
  ) cfg.devices;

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
        example."0123456789abcdef0123456789abcdef".enabledPlugins = [ "clipboard" ];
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
          assertion = lib.all nameType.check (lib.attrNames cfg.devices);
          message = "KDE Connect device IDs may only contain letters, digits, underscores and hyphens.";
        }
      ];

      home.packages = [ cfg.package ];
      xdg.configFile = deviceFiles;

      systemd.user.services.kdeconnect = {
        Unit = {
          Description = "Adds communication between your desktop and your smartphone";
          After = [ "graphical-session.target" ];
          PartOf = [ "graphical-session.target" ];
          X-Restart-Triggers = lib.mkIf (deviceFiles != { }) [
            (builtins.hashString "sha256" (builtins.toJSON deviceFiles))
          ];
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
