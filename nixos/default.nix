{
  config,
  lib,
  pkgs,
  utils,
  ...
}:

let
  inherit (lib) mkIf;
  cfg = config.home-manager;
  driverVersion = if cfg.enableLegacyProfileManagement then "0" else "1";

  baseService = username: {
    Type = "oneshot";
    RemainAfterExit = "yes";
    TimeoutStartSec = "5m";
    SyslogIdentifier = "hm-activate-${username}";
  };

  baseUnit = username: {
    description = "Home Manager environment for ${username}";
    stopIfChanged = false;
    serviceConfig = baseService username;
    environment = lib.mkMerge [
      {
        # needed to run qt programs like kwriteconfig
        QT_QPA_PLATFORM = "offscreen";
      }
      (mkIf cfg.verbose { VERBOSE = "1"; })
      (mkIf (cfg.backupCommand != null) {
        HOME_MANAGER_BACKUP_COMMAND = cfg.backupCommand;
      })
      (mkIf (cfg.backupFileExtension != null) {
        HOME_MANAGER_BACKUP_EXT = cfg.backupFileExtension;
      })
      (mkIf cfg.overwriteBackup {
        HOME_MANAGER_BACKUP_OVERWRITE = "1";
      })
    ];
  };

  # dispatch to appropriate activation script based on the user supplied as the
  # sole positional parameter
  activateUserScript = pkgs.writeShellApplication {
    name = "hm-activate-user";

    inheritPath = true;
    runtimeEnv = {
      HM_ACTIVATE_USER_DRIVER_VERSION = driverVersion;
      HM_ACTIVATE_USER_MAPPINGS_FILE = pkgs.writeShellScript "hm-activate-user-mappings.sh" ''
        readonly -A hmUsers=(
          ${lib.concatMapStringsSep "\n" (user: ''
            [${lib.escapeShellArg user.home.username}]=${lib.escapeShellArg user.home.activationPackage}
          '') (builtins.attrValues cfg.users)}
        )

        readonly -A hmUids=(
          ${lib.concatMapStringsSep "\n" (
            user:
            lib.optionalString (user.home.uid != null) ''
              [${lib.escapeShellArg (toString user.home.uid)}]=${lib.escapeShellArg user.home.activationPackage}
            ''
          ) (builtins.attrValues cfg.users)}
        )
      '';
    };

    runtimeInputs = with pkgs; [ coreutils ];

    text = builtins.readFile ./hm-activate-user.sh;
  };
in
{
  imports = [ ./common.nix ];

  options.home-manager.startAsUserService = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = ''
      Whether to activate each user's environment on demand, when
      they log in, using a systemd user service.  If this option is
      off, all configured users' environments are instead activated
      during boot-up.

      This option needs to be turned on in any situation where users'
      home directories are not available until they log in; for
      example, when using pam_mount.

      Other usage scenarios are still experimental.  It may speed up
      boot when there are many users; this has not yet been confirmed.
      It could break configurations where the configured users do not
      (or do not always) run their processes within a complete
      systemd-managed user context.
    '';
  };

  config = lib.mkMerge [
    { home-manager.extraSpecialArgs.nixosConfig = config; }

    (mkIf (!cfg.startAsUserService && cfg.users != { }) {
      systemd.services = lib.mapAttrs' (
        _: usercfg:
        let
          inherit (usercfg.home) username homeDirectory activationPackage;
        in
        lib.nameValuePair "home-manager-${utils.escapeSystemdPath username}" (
          lib.attrsets.recursiveUpdate (baseUnit username) {
            wantedBy = [ "multi-user.target" ];
            wants = [ "nix-daemon.socket" ];
            after = [ "nix-daemon.socket" ];
            before = [ "systemd-user-sessions.service" ];

            unitConfig.RequiresMountsFor = homeDirectory;
            serviceConfig.User = username;
            serviceConfig.ExecStart =
              let
                systemctl = "XDG_RUNTIME_DIR=\${XDG_RUNTIME_DIR:-/run/user/$UID} systemctl";

                sed = "${pkgs.gnused}/bin/sed";

                exportedSystemdVariables = lib.concatStringsSep "|" [
                  "DBUS_SESSION_BUS_ADDRESS"
                  "DISPLAY"
                  "WAYLAND_DISPLAY"
                  "XAUTHORITY"
                  "XDG_RUNTIME_DIR"
                ];

                setupEnv = pkgs.writeScript "hm-setup-env" ''
                  #! ${pkgs.runtimeShell} -el

                  # The activation script is run by a login shell to make sure
                  # that the user is given a sane environment.
                  # If the user is logged in, import variables from their current
                  # session environment.
                  eval "$(
                    ${systemctl} --user show-environment 2> /dev/null \
                    | ${sed} -En '/^(${exportedSystemdVariables})=/s/^/export /p'
                  )"

                  exec "$1/activate" --driver-version ${driverVersion}
                '';
              in
              "${setupEnv} ${activationPackage}";
          }
        )
      ) cfg.users;
    })

    (mkIf (cfg.startAsUserService && cfg.users != { }) {
      systemd.user.services.home-manager =
        let
          baseUnitForUser = baseUnit "%u";
        in
        baseUnitForUser
        // {
          # this _should_ depend on nix-daemon.socket, as the system-service
          # version of this unit does, but systemd doesn't allow user units
          # to depend on system units
          unitConfig.RequiresMountsFor = "%h";
          serviceConfig = (baseUnitForUser.serviceConfig // { }) // {
            ExecStart = "${lib.getExe activateUserScript} %u";
          };
        };

      # Without this will not reload home conf
      # of logged user on system activation
      # it will also start the unit on startup
      system.userActivationScripts.home-manager = {
        text = "${pkgs.systemd}/bin/systemctl --user restart home-manager";
        deps = [ ];
      };
    })
  ];
}
