# https://github.com/NixOS/nixpkgs/blob/master/pkgs/development/tools/pnpm/default.nix
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkIf mkOption types;

  cfg = config.programs.pnpm;

  yamlFormat = pkgs.formats.yaml { };

  # https://pnpm.io/configuring#global-configuration
  configDir =
    if config.xdg.enable then
      "${config.xdg.configHome}/pnpm"
    else if pkgs.stdenv.hostPlatform.isDarwin then
      "${config.home.homeDirectory}/Library/Preferences/pnpm"
    else
      "${config.home.homeDirectory}/.config/pnpm";

  # https://pnpm.io/11.x/settings#storedir
  defaultPnpmHome =
    if config.xdg.enable then
      "${config.xdg.dataHome}/pnpm"
    else if pkgs.stdenv.hostPlatform.isDarwin then
      "${config.home.homeDirectory}/Library/pnpm"
    else
      "${config.home.homeDirectory}/.local/share/pnpm";
in
{
  meta.maintainers = with lib.maintainers; [ typeparameter ];

  options = {
    programs.pnpm = {
      enable = lib.mkEnableOption "{command}`pnpm` user config";

      package = lib.mkPackageOption pkgs "pnpm" { nullable = true; };

      pnpmHome = mkOption {
        type = types.str;
        default = defaultPnpmHome;
        defaultText = lib.literalExpression ''
          if config.xdg.enable then
            "''${config.xdg.dataHome}/pnpm"
          else if pkgs.stdenv.hostPlatform.isDarwin then
            "''${config.home.homeDirectory}/Library/pnpm"
          else
            "''${config.home.homeDirectory}/.local/share/pnpm"
        '';
        example = lib.literalExpression "\${config.home.homeDirectory}/.pnpm";
        description = ''
          The pnpm home directory. This sets {env}`PNPM_HOME`, which controls
          the default locations of pnpm's package store, globally installed
          packages, and global executables.
        '';
      };

      settings = mkOption {
        inherit (yamlFormat) type;
        default = { };
        example = {
          minimumReleaseAge = 4320;
          saveExact = true;
          trustPolicy = "no-downgrade";
        };
        description = ''
          Global pnpm settings written to {file}`config.yaml` in pnpm's
          configuration directory. Requires pnpm 11 or later.

          Settings that define a project's structure, such as `nodeLinker`,
          are only read from a project's {file}`pnpm-workspace.yaml`; pnpm
          ignores them here. See <https://pnpm.io/settings> for available
          settings.
        '';
      };
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion =
          let
            version = lib.getVersion cfg.package;
          in
          cfg.settings == { } || cfg.package == null || version == "" || lib.versionAtLeast version "11";
        message = "programs.pnpm.settings requires pnpm 11 or later.";
      }
    ];

    home = {
      packages = mkIf (cfg.package != null) [ cfg.package ];

      file."${configDir}/config.yaml" = mkIf (cfg.settings != { }) {
        source = yamlFormat.generate "pnpm-config.yaml" cfg.settings;
      };

      sessionVariables = {
        PNPM_HOME = cfg.pnpmHome;
        PNPM_CONFIG_HOME = mkIf (cfg.settings != { }) configDir;
      };

      sessionPath = [
        (
          if (cfg.settings.globalBinDir or null) != null then
            cfg.settings.globalBinDir
          else
            "${cfg.pnpmHome}/bin"
        )
      ];
    };
  };
}
