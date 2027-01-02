{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.neverest;
  tomlFormat = pkgs.formats.toml { };

  enabledAccounts = lib.filterAttrs (
    _: a: a.enable && a.neverest.enable
  ) config.accounts.email.accounts;

  # Neverest resolves a `server` without a scheme to its implicit-TLS scheme
  # (imaps/smtps). STARTTLS and cleartext both need the plain scheme, the
  # former with `starttls = true`.
  mkServer =
    scheme: endpoint:
    let
      authority = endpoint.host + lib.optionalString (endpoint.port != null) ":${toString endpoint.port}";
      implicitTls = endpoint.tls.enable && !endpoint.tls.useStartTls;
    in
    {
      server = if implicitTls then authority else "${scheme}://${authority}";
    }
    // lib.optionalAttrs (endpoint.tls.enable && endpoint.tls.useStartTls) { starttls = true; };

  # `passwordCommand` is already split into an argv list, which neverest runs
  # directly with no shell in between.
  mkSasl = acc: {
    plain = {
      username = acc.userName;
      password.command = acc.passwordCommand;
    };
  };

  mkAccount =
    acc:
    let
      nv = acc.neverest;
      filters = nv.mailboxFilters;
      collectionFilter =
        if filters == null then
          { }
        else if filters.include != [ ] then
          { inherit (filters) include; }
        else if filters.exclude != [ ] then
          { inherit (filters) exclude; }
        else
          { };

      imap =
        mkServer "imap" acc.imap
        // {
          sasl = mkSasl acc;
        }
        // lib.optionalAttrs (collectionFilter != { }) {
          collection.filter = collectionFilter;
        };

      readOnly = {
        collection = {
          create = false;
          delete = false;
          rename = false;
        };
        flag.update = false;
        item = {
          create = false;
          delete = false;
          update = false;
        };
      };
    in
    lib.foldl' lib.recursiveUpdate
      {
        imap = lib.recursiveUpdate imap (lib.optionalAttrs nv.protectServer readOnly);
      }
      [
        (lib.optionalAttrs (acc.smtp != null && acc.smtp.host != null) {
          smtp = mkServer "smtp" acc.smtp // {
            sasl = mkSasl acc;
          };
        })
        (lib.optionalAttrs (nv.connections != null) { inherit (nv) connections; })
        (lib.optionalAttrs (nv.since != null) { mail.filter.since = nv.since; })
        nv.extraConfig
      ];
in
{
  meta.maintainers = [ lib.maintainers.philocalyst ];

  options = {
    programs.neverest = {
      enable = lib.mkEnableOption "Neverest, a CLI to synchronize mails, contacts and calendars";

      package = lib.mkPackageOption pkgs "neverest" { };

      settings = lib.mkOption {
        inherit (tomlFormat) type;
        default = { };
        example = lib.literalExpression ''
          {
            contact.merger = "tcard merge {base} {local} {remote} --output {output}";
            accounts.personal = {
              carddav.server = "dav.example.org";
            };
          }
        '';
        description = ''
          Configuration written to {file}`$XDG_CONFIG_HOME/neverest/config.toml`.
          Accounts generated from {option}`accounts.email.accounts` are
          merged in, and values set here take precedence over them. See
          <https://github.com/pimalaya/neverest/blob/master/config.sample.toml>
          for the available options.
        '';
      };
    };

    accounts.email.accounts = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule (import ./accounts.nix));
    };
  };

  config = lib.mkIf cfg.enable {
    assertions =
      let
        check =
          cond: msg:
          let
            bad = builtins.attrNames (lib.filterAttrs cond enabledAccounts);
          in
          {
            assertion = bad == [ ];
            message = "neverest: ${msg}: ${builtins.concatStringsSep ", " bad}";
          };
      in
      [
        (check (_: a: a.imap == null) "missing IMAP configuration")
        (check (_: a: a.passwordCommand == null) "missing passwordCommand")
        (check (_: a: a.userName == null) "missing userName")
        (check (name: _: lib.hasInfix "/" name) "account names must not contain '/'")
        (check (
          _: a:
          let
            f = a.neverest.mailboxFilters;
          in
          f != null && f.include != [ ] && f.exclude != [ ]
        ) "mailboxFilters.include and exclude are mutually exclusive")
      ];

    home.packages = [ cfg.package ];

    xdg.configFile."neverest/config.toml" = lib.mkIf (enabledAccounts != { } || cfg.settings != { }) {
      source = tomlFormat.generate "neverest-config.toml" (
        lib.recursiveUpdate { accounts = lib.mapAttrs (_: mkAccount) enabledAccounts; } cfg.settings
      );
    };
  };
}
