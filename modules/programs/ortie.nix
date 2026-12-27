{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib)
    all
    attrValues
    mkEnableOption
    mkIf
    mkOption
    types
    ;

  cfg = config.programs.ortie;

  tomlFormat = pkgs.formats.toml { };

  # Thunderbird's Google OAuth registration — a *verified* app (no
  # unverified-app block, no user cap), taken from Thunderbird's shipped
  # source (`mailnews/base/src/OAuth2Providers.sys.mjs` in comm-central). A
  # public desktop client: the "secret" is an identifier, not an authenticator
  # (RFC 8252). Mozilla rotates these credentials occasionally — when auth
  # starts failing with `invalid_client` after a Thunderbird update, re-fetch
  # the pair from that file and update the two credentials options.
  googlePreset = account: {
    client-id = cfg.credentials.googleClientId;
    client-secret.raw = cfg.credentials.googleClientSecret;

    extras.access_type = "offline";
    auto-refresh = true;
    endpoints = {
      authorization = "https://accounts.google.com/o/oauth2/v2/auth";
      token = "https://oauth2.googleapis.com/token";
    };
    # Account-level, not under `endpoints` — ortie refuses a `scopes` field
    # there ("unknown field", verified against ortie 2.1.0).
    inherit (account.google) scopes;
    storage = {
      read.command = "cat ${account.google.tokenFile} 2>/dev/null || true";
      write.command = "umask 077; cat > ${account.google.tokenFile}";
    };
  };

  # The typed `google` namespace never reaches the TOML: an account renders
  # as its freeform keys with the preset deep-merged on top when
  # `google.enable` (so a freeform `extras.*` survives beside the preset's).
  renderAccount =
    account:
    lib.recursiveUpdate (builtins.removeAttrs account [ "google" ]) (
      lib.optionalAttrs account.google.enable (googlePreset account)
    );

  finalSettings =
    builtins.removeAttrs cfg.settings [ "accounts" ]
    // lib.optionalAttrs (cfg.settings.accounts != { }) {
      accounts = lib.mapAttrs (_: renderAccount) cfg.settings.accounts;
    };

  googleAccounts = attrValues cfg.settings.accounts;

  googleCredentialsSet =
    cfg.credentials.googleClientId != "" && cfg.credentials.googleClientSecret != "";
in
{
  meta.maintainers = with lib.maintainers; [ o_abreu ];

  options.programs.ortie = {
    enable = mkEnableOption "ortie, Pimalaya's CLI to manage OAuth 2.0 tokens";

    package = lib.mkPackageOption pkgs "ortie" { };

    settings = mkOption {
      type = types.submodule {
        # Freeform TOML, himalaya-module style: every key ortie accepts
        # (config.sample.toml) can be set, and definitions split across
        # modules are deep-merged by the module system — lists concatenate,
        # conflicting scalars fail the eval.
        freeformType = tomlFormat.type;

        options.accounts = mkOption {
          type = types.attrsOf (
            types.submodule {
              freeformType = tomlFormat.type;

              options.google = {
                enable = mkEnableOption "Pimalaya's Google provider preset";

                tokenFile = mkOption {
                  type = types.str;
                  description = ''
                    Path of the JSON file ortie stores this account's token in,
                    wired into the preset's storage read/write commands.
                  '';
                };

                scopes = mkOption {
                  type = types.listOf types.str;
                  # Mail only by default — the smallest set most mail users
                  # need. Re-add calendar/contacts/tasks per-account if a
                  # consumer needs them.
                  default = [ "https://mail.google.com/" ];
                  description = "OAuth 2.0 scopes granted to the access token.";
                };
              };
            }
          );
          default = { };
          description = ''
            ortie OAuth 2.0 accounts. One attribute per `-a <NAME>` account;
            declared keys (`google.*`) render provider presets, everything
            else passes through to TOML verbatim (e.g. `default = true`).
          '';
        };
      };
      default = { };
      description = ''
        ortie's TOML configuration, deep-merged across every module setting
        it. The typed `accounts` namespace is stripped before serialization
        and rendered from its typed options plus provider presets.
        See <https://github.com/pimalaya/ortie/blob/master/config.sample.toml>
        for supported values.
      '';
    };

    credentials = mkOption {
      type = types.submodule {
        options = {
          googleClientId = mkOption {
            type = types.str;
            default = "";
            description = ''
              Google OAuth client id for the Google provider presets.
              Thunderbird's verified registration (see the module comments)
              is a sensible public default.
            '';
          };

          googleClientSecret = mkOption {
            type = types.str;
            default = "";
            description = ''
              Google OAuth client secret for the Google provider presets,
              as above. Consider injecting this through your secret
              management solution (for example a sops-nix placeholder
              rendered at activation).
            '';
          };
        };
      };
      default = { };
      description = ''
        Credential values for the rendered TOML. The module is
        secret-manager-agnostic: whatever is set here is rendered verbatim
        into {option}`programs.ortie.configFile`.
      '';
    };

    manageConfig = mkOption {
      type = types.bool;
      default = true;
      description = ''
        Whether to install the rendered configuration to
        {file}`$XDG_CONFIG_HOME/ortie/config.toml`. Disable this when you
        render {option}`programs.ortie.configFile` through your secret
        management solution instead (for example sops-nix templates), since
        the config file may carry OAuth credentials.
      '';
    };

    configFile = mkOption {
      type = types.nullOr types.package;
      readOnly = true;
      description = ''
        Rendered ortie TOML, null when {option}`programs.ortie.settings` is
        empty. Wire it into your secret management solution when
        {option}`programs.ortie.manageConfig` is disabled.
      '';
    };
  };

  config = lib.mkMerge [
    {
      programs.ortie.configFile = lib.mkIf (finalSettings != { }) (
        tomlFormat.generate "ortie-config.toml" finalSettings
      );
    }
    (lib.mkIf cfg.enable { home.packages = [ cfg.package ]; })
    (lib.mkIf (cfg.enable && cfg.manageConfig && finalSettings != { }) {
      xdg.configFile."ortie/config.toml".source = cfg.configFile;
    })
    {
      assertions = [
        {
          assertion =
            !(cfg.settings.accounts != { })
            || all (account: !account.google.enable || googleCredentialsSet) googleAccounts;
          message = ''
            programs.ortie: accounts with `google.enable` require
            programs.ortie.credentials.googleClientId and
            programs.ortie.credentials.googleClientSecret (Thunderbird's
            verified registration — see the module comments).
          '';
        }
      ];
    }
  ];
}
