{
  pkgs,

  # Note, this should be "the standard library" + HM extensions.
  lib,

  # Whether to enable module type checking.
  check ? true,

  # If disabled, the pkgs attribute passed to this function is used instead.
  useNixpkgsModule ? true,

  # Whether to only import the required modules, and let the user add modules
  # manually
  minimal ? false,
}:

let
  hasNixSuffix = lib.hasSuffix ".nix";

  modules = builtins.concatLists [
    [
      # keep-sorted start case=no numeric=yes
      ./accounts/calendar.nix
      ./accounts/contacts.nix
      ./accounts/email.nix
      ./config/home-cursor.nix
      ./config/i18n.nix
      ./dbus.nix
      ./files.nix
      ./home-environment.nix
      ./i18n/input-method/default.nix
      ./launchd/default.nix
      ./manual.nix
      ./misc/dconf.nix
      ./misc/debug.nix
      ./misc/editorconfig.nix
      ./misc/fontconfig.nix
      ./misc/gtk
      ./misc/lib.nix
      ./misc/mozilla-messaging-hosts.nix
      ./misc/news
      ./misc/nix
      ./misc/numlock.nix
      ./misc/pam.nix
      ./misc/qt
      ./misc/shell.nix
      ./misc/specialisation.nix
      ./misc/ssh-auth-sock.nix
      ./misc/submodule-support.nix
      ./misc/tmpfiles.nix
      ./misc/uninstall.nix
      ./misc/version.nix
      ./misc/vte.nix
      ./misc/xdg
      ./misc/xfconf.nix
      ./services-modular
      ./systemd.nix
      ./targets/darwin
      ./targets/generic-linux.nix
      ./wayland.nix
      ./xresources.nix
      ./xsession.nix
      # keep-sorted end
      (pkgs.path + "/nixos/modules/misc/assertions.nix")
      (pkgs.path + "/nixos/modules/misc/meta.nix")
      # Module deprecations and removals
      ./deprecations.nix
    ]

    (lib.optional useNixpkgsModule ./misc/nixpkgs.nix)

    (lib.optional (!useNixpkgsModule) (
      lib.warn "useNixpkgsModule is going to be ineffective after 26.11" ./misc/nixpkgs-disabled.nix
    ))

    (
      if minimal then
        [
          ./programs/bash.nix
          ./programs/autojump.nix # Dependency of bash module
          ./programs/fish.nix
          ./programs/man # Dependency of fish module
          ./programs/zsh
          ./programs/ion.nix
          ./programs/nushell.nix
          ./services/window-managers/i3-sway/default.nix # Dependency of home-cursor module
        ]
      else
        lib.concatMap
          (
            dir:
            lib.pipe (builtins.readDir dir) [
              (lib.filterAttrs (path: kind: kind == "directory" || (kind == "regular" && hasNixSuffix path)))
              (lib.mapAttrsToList (path: _kind: lib.path.append dir path))
            ]
          )
          [
            ./services
            ./programs
          ]
    )
  ];

  pkgsModule =
    { config, ... }:
    {
      config = {
        _module.args.baseModules = modules;
        _module.args.pkgsPath = lib.mkDefault (
          if lib.versionAtLeast config.home.stateVersion "20.09" then pkgs.path else <nixpkgs>
        );
        _module.args.pkgs = lib.mkDefault pkgs;
        _module.check = check;
        lib = lib.hm;
      }
      // lib.optionalAttrs useNixpkgsModule {
        nixpkgs.system = lib.mkDefault pkgs.stdenv.hostPlatform.system;
      };
    };

in
modules ++ [ pkgsModule ]
