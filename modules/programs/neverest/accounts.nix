{ lib, ... }:
{
  options.neverest = {
    enable = lib.mkEnableOption "synchronization using Neverest";

    connections = lib.mkOption {
      type = lib.types.nullOr lib.types.ints.positive;
      default = null;
      example = 4;
      description = ''
        Maximum number of concurrent connections per source used to fetch
        message bodies. Keep it under the provider's per-account connection
        limit. When null, neverest's default (4) is used.
      '';
    };

    since = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "6mo";
      description = ''
        Oldest mail to synchronize, by its `Date` header: a duration such as
        `30d`, `2w`, `6mo` or `1y`, a date such as `2026-01-01`, or an RFC 3339
        instant. Older mail is neither listed nor deleted. When null, all mail
        is synchronized.
      '';
    };

    mailboxFilters = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.submodule {
          options = {
            include = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              default = [ ];
              example = [
                "INBOX"
                "Sent"
              ];
              description = "Mailboxes to include. Mutually exclusive with {option}`exclude`.";
            };
            exclude = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              default = [ ];
              example = [ "Spam" ];
              description = "Mailboxes to exclude. Mutually exclusive with {option}`include`.";
            };
          };
        }
      );
      default = null;
      description = ''
        Restrict which mailboxes neverest synchronizes.
        Set {option}`include` or {option}`exclude`, not both.
        When null, all mailboxes are synchronized.
      '';
    };

    protectServer = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Forbid neverest from changing anything on the IMAP server: no
        mailbox is created, renamed or deleted there, and no message is
        created, updated, deleted or has its flags changed. The server is
        then only read from, which is useful when it is the authoritative
        source.
      '';
    };

    extraConfig = lib.mkOption {
      type = lib.types.attrs;
      default = { };
      example = {
        store.purge-after = "90d";
        imap.id.auto = true;
      };
      description = ''
        Extra configuration recursively merged into this account's
        `[accounts.<name>]` table. Keys follow neverest's account schema, see
        <https://github.com/pimalaya/neverest/blob/master/config.sample.toml>.
        Neverest refuses unknown keys, so a misspelled key makes the whole
        configuration fail to load.
      '';
    };
  };
}
