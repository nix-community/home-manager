{
  config,
  lib,
  confSections,
  confSection,
  ...
}:
let
  inherit (lib) literalExpression mkOption types;

  legacyNotmuch =
    config.programs.aerc.package != null
    && lib.versionOlder (lib.getVersion config.programs.aerc.package) "0.22.0";

  mapAttrNames =
    f: attr:
    lib.listToAttrs (
      lib.attrValues (
        lib.mapAttrs (k: v: {
          name = f k;
          value = v;
        }) attr
      )
    );

  addAccountName = name: k: "${k}:account=${name}";

  oauth2Params = mkOption {
    type =
      with types;
      nullOr (submodule {
        options = {
          token_endpoint = mkOption {
            type = nullOr str;
            default = null;
            description = "The OAuth2 token endpoint.";
          };
          client_id = mkOption {
            type = nullOr str;
            default = null;
            description = "The OAuth2 client identifier.";
          };
          client_secret = mkOption {
            type = nullOr str;
            default = null;
            description = ''
              The OAuth2 client secret. When the matching `imapAuth` or
              `smtpAuth` is `oauthbearer` or `xoauth2`, it is URL-encoded
              into the IMAP `source` or SMTP `outgoing` URL in
              {file}`accounts.conf`, which is written to the world-readable
              Nix store, so avoid using a client secret that needs to stay
              private. Aerc uses the output of
              [](#opt-accounts.email.accounts._name_.passwordCommand) as the
              access token, or as the refresh token when `token_endpoint` is
              set, so the token can stay out of the Nix store.
            '';
          };
          scope = mkOption {
            type = nullOr str;
            default = null;
            description = "The OAuth2 requested scope.";
          };
        };
      });
    default = null;
    example = {
      token_endpoint = "<token_endpoint>";
    };
    description = ''
      Sets the oauth2 params if authentication mechanism oauthbearer or
      xoauth2 is used.
      See {manpage}`aerc-imap(5)`.
    '';
  };

in
{
  type = mkOption {
    type = types.attrsOf (
      types.submodule {
        options.aerc = {
          enable = lib.mkEnableOption "aerc";
          extraAccounts = mkOption {
            type = confSection;
            default = { };
            example = {
              source = "maildir://~/Maildir/example";
            };
            description = ''
              Extra config added to the configuration section for this account in
              {file}`accounts.conf`. See [](#opt-programs.aerc.extraConfig)
              for the configuration directory and required permission setting,
              and {manpage}`aerc-accounts(5)` for the syntax.
            '';
          };

          extraBinds = mkOption {
            type = confSections;
            default = { };
            example = literalExpression ''{ messages = { d = ":move ''${folder.trash}<Enter>"; }; }'';
            description = ''
              Extra bindings specific to this account, added to
              {file}`binds.conf` in aerc's configuration directory
              (see [](#opt-programs.aerc.extraConfig)).
              See {manpage}`aerc-binds(5)`.
            '';
          };

          extraConfig = mkOption {
            type = confSections;
            default = { };
            example = {
              ui = {
                sidebar-width = 25;
              };
            };
            description = ''
              Config specific to this account, added to {file}`aerc.conf`.
              Aerc only supports per-account UI configuration.
              For other sections and the configuration directory location,
              see [](#opt-programs.aerc.extraConfig).
              See {manpage}`aerc-config(5)`.
            '';
          };

          imapAuth = mkOption {
            type =
              with types;
              nullOr (enum [
                "oauthbearer"
                "xoauth2"
              ]);
            default = null;
            example = "auth";
            description = ''
              Sets the authentication mechanism if imap is used as the incoming
              method.
              See {manpage}`aerc-imap(5)`.
            '';
          };

          imapOauth2Params = oauth2Params;

          smtpAuth = mkOption {
            type =
              with types;
              nullOr (enum [
                "none"
                "plain"
                "login"
                "oauthbearer"
                "xoauth2"
              ]);
            default = "plain";
            example = "auth";
            description = ''
              Sets the authentication mechanism if smtp is used as the outgoing
              method.
              See {manpage}`aerc-smtp(5)`.
            '';
          };

          smtpOauth2Params = oauth2Params;
        };
      }
    );
  };

  mkAccount =
    _name: account:
    let
      nullOrMap = f: v: if v == null then v else f v;

      optPort = port: if port != null then ":${toString port}" else "";

      optAttr = k: v: if v != null && v != [ ] && v != "" then { ${k} = v; } else { };

      optPwCmd = k: p: optAttr "${k}-cred-cmd" (nullOrMap (lib.concatStringsSep " ") p);

      useOauth =
        auth:
        builtins.elem auth [
          "oauthbearer"
          "xoauth2"
        ];

      oauthParams =
        { auth, params }:
        if useOauth auth && params != null && params != { } then
          "?"
          + builtins.concatStringsSep "&" (
            lib.attrsets.mapAttrsToList (k: v: k + "=" + lib.strings.escapeURL v) (
              lib.attrsets.filterAttrs (_k: v: v != null) params
            )
          )
        else
          "";

      mkConfig = {
        notmuch =
          cfg:
          {
            source = "notmuch://${lib.optionalString legacyNotmuch config.accounts.email.maildirBasePath}";
            maildir-account-path = cfg.maildir.path;
          }
          // lib.optionalAttrs legacyNotmuch { maildir-store = config.accounts.email.maildirBasePath; };
        maildir = cfg: {
          source = "maildir://${config.accounts.email.maildirBasePath}/${cfg.maildir.path}";
        };

        maildirpp = cfg: {
          source = "maildirpp://${config.accounts.email.maildirBasePath}/${cfg.maildir.path}/Inbox";
        };

        imap =
          {
            userName,
            imap,
            passwordCommand,
            ...
          }@cfg:
          let
            loginMethod' = if cfg.aerc.imapAuth != null then "+${cfg.aerc.imapAuth}" else "";

            oauthParams' = oauthParams {
              auth = cfg.aerc.imapAuth;
              params = cfg.aerc.imapOauth2Params;
            };

            protocol =
              if imap.tls.enable then
                if imap.tls.useStartTls then "imap" else "imaps${loginMethod'}"
              else
                "imap+insecure";

            userName' = lib.strings.escapeURL userName;
            port' = optPort imap.port;

          in
          {
            source = "${protocol}://${userName'}@${imap.host}${port'}${oauthParams'}";
          }
          // optPwCmd "source" passwordCommand;

        jmap =
          {
            userName,
            jmap,
            passwordCommand,
            ...
          }:
          let
            userName' = if jmap.useOauth then "" else lib.strings.escapeURL userName;

            protocol = if jmap.useOauth then "jmap+oauthbearer" else "jmap";

            cleanSessionUrl = lib.removePrefix "https://" jmap.sessionUrl;
            # aerc does not look up jmap session from the host
            # we need to specify the session url manually
            jmapHost' = if jmap.host != null then "${jmap.host}/.well-known/jmap" else cleanSessionUrl;
          in
          {
            source = "${protocol}://${userName'}@${jmapHost'}";
            outgoing = "jmap://";
          }
          // optPwCmd "source" passwordCommand;

        fastmail =
          { passwordCommand, ... }:
          {
            source = "jmap+oauthbearer://@api.fastmail.com/jmap/session";
            outgoing = "jmap://";
          }
          // optPwCmd "source" passwordCommand;

        smtp =
          {
            userName,
            smtp,
            passwordCommand,
            ...
          }@cfg:
          let
            loginMethod' = if cfg.aerc.smtpAuth != null then "+${cfg.aerc.smtpAuth}" else "";

            oauthParams' = oauthParams {
              auth = cfg.aerc.smtpAuth;
              params = cfg.aerc.smtpOauth2Params;
            };

            protocol =
              if smtp.tls.enable then
                if smtp.tls.useStartTls then "smtp${loginMethod'}" else "smtps${loginMethod'}"
              else
                "smtp+insecure${loginMethod'}";

            userName' = lib.strings.escapeURL userName;
            port' = optPort smtp.port;

          in
          {
            outgoing = "${protocol}://${userName'}@${smtp.host}${port'}${oauthParams'}";
          }
          // optPwCmd "outgoing" passwordCommand;

        msmtp = _cfg: { outgoing = "msmtpq --read-envelope-from --read-recipients"; };

      };

      basicCfg =
        account:
        {
          from = "${account.realName} <${account.address}>";
        }
        // (optAttr "copy-to" account.folders.sent)
        // (optAttr "default" account.folders.inbox)
        // (optAttr "postpone" account.folders.drafts)
        // (optAttr "aliases" account.aliases);

      sourceCfg =
        account:
        if account.flavor == "fastmail.com" then
          mkConfig.fastmail account
        else if account.notmuch.enable then
          mkConfig.notmuch account
        else if
          account.mbsync.enable && account.mbsync.flatten == null && account.mbsync.subFolders == "Maildir++"
        then
          mkConfig.maildirpp account
        else if account.mbsync.enable || account.offlineimap.enable then
          mkConfig.maildir account
        else if account.jmap != null then
          mkConfig.jmap account
        else if account.imap != null then
          mkConfig.imap account
        else
          { };

      outgoingCfg =
        account:
        if account.msmtp.enable then
          mkConfig.msmtp account
        else if account.jmap != null then
          { }
        else if account.smtp != null then
          mkConfig.smtp account
        else
          { };

      gpgCfg =
        account:
        lib.optionalAttrs (account.gpg != null) {
          pgp-key-id = account.gpg.key;
          pgp-auto-sign = account.gpg.signByDefault;
          pgp-opportunistic-encrypt = account.gpg.encryptByDefault;
        };

    in
    (basicCfg account)
    // (sourceCfg account)
    // (outgoingCfg account)
    // (gpgCfg account)
    // account.aerc.extraAccounts;

  mkAccountConfig = name: account: mapAttrNames (addAccountName name) account.aerc.extraConfig;

  mkAccountBinds = name: account: mapAttrNames (addAccountName name) account.aerc.extraBinds;
}
