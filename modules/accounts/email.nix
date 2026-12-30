{ config, lib, ... }:

let
  inherit (lib)
    mkDefault
    mkIf
    mkOption
    types
    ;

  cfg = config.accounts.email;
  enabledAccounts = lib.filterAttrs (_n: v: v.enable) cfg.accounts;

  gpgModule = types.submodule {
    options = {
      key = mkOption {
        type = types.str;
        description = ''
          The key to use as listed in {command}`gpg --list-keys`.
        '';
      };

      signByDefault = mkOption {
        type = types.bool;
        default = false;
        description = "Sign messages by default.";
      };

      encryptByDefault = mkOption {
        type = types.bool;
        default = false;
        description = "Encrypt outgoing messages by default.";
      };
    };
  };

  signatureModule = types.submodule {
    options = {
      text = mkOption {
        type = types.str;
        default = "";
        example = ''
          --
          Luke Skywalker
          May the force be with you.
        '';
        description = ''
          Signature content.
        '';
      };

      delimiter = mkOption {
        type = types.str;
        default = ''
          --
        '';
        example = lib.literalExpression ''
          ~*~*~*~*~*~*~*~*~*~*~*~
        '';
        description = ''
          The delimiter used between the document and the signature.
        '';
      };

      command = mkOption {
        type = with types; nullOr path;
        default = null;
        example = lib.literalExpression ''
          pkgs.writeScript "signature" "echo This is my signature"
        '';
        description = "A command that generates a signature.";
      };

      showSignature = mkOption {
        type = types.enum [
          "append"
          "attach"
          "none"
        ];
        default = "none";
        description = "Method to communicate the signature.";
      };

      htmlFormat = mkOption {
        type = types.bool;
        default = false;
        description = ''
          Whether Thunderbird should interpret {option}`text` as an HTML signature.

          This maps to Thunderbird's `mail.identity.id_*.htmlSigFormat`
          preference. The signature content itself is still written through
          `mail.identity.id_*.htmlSigText`.
        '';
      };
    };
  };

  tlsModule = types.submodule {
    options = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = ''
          Whether to enable TLS/SSL.
        '';
      };

      useStartTls = mkOption {
        type = types.bool;
        default = false;
        description = ''
          Whether to use STARTTLS. This is discouraged and should be avoided if
          possible. See <https://datatracker.ietf.org/doc/html/rfc8314> for
          more.
        '';
      };

      certificatesFile = mkOption {
        type = types.nullOr types.path;
        default = config.accounts.email.certificatesFile;
        defaultText = "config.accounts.email.certificatesFile";
        description = ''
          Path to file containing certificate authorities that should
          be used to validate the connection authenticity. If
          `null` then the system default is used.
          Note, if set then the system default may still be accepted.
        '';
      };
    };
  };

  authenticationOption = mkOption {
    type = types.nullOr (
      types.either types.str (
        types.enum [
          "anonymous"
          "apop"
          "clear"
          "cram_md5"
          "digest_md5"
          "gssapi"
          "login"
          "ntlm"
          "plain"
          "xoauth2"
        ]
      )
    );
    default = null;
    example = "plain";
    description = "The authentication mechanism.";
  };

  imapModule = types.submodule {
    options = {
      host = mkOption {
        type = types.str;
        example = "imap.example.org";
        description = ''
          Hostname of IMAP server.
        '';
      };

      port = mkOption {
        type = types.nullOr types.port;
        default = null;
        example = 993;
        description = ''
          The port on which the IMAP server listens. If
          `null` then the default port is used.
        '';
      };

      authentication = authenticationOption;

      tls = mkOption {
        type = tlsModule;
        default = { };
        description = ''
          Configuration for secure connections.
        '';
      };
    };
  };

  jmapModule = types.submodule {
    options = {
      host = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "jmap.example.org";
        description = ''
          Hostname of JMAP server.

          If both this option and [](#opt-accounts.email.accounts._name_.jmap.sessionUrl) are specified,
          `host` is preferred by applications when establishing a
          session.
        '';
      };

      sessionUrl = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "https://jmap.example.org:443/.well-known/jmap";
        description = ''
          URL for the JMAP Session resource.

          If both this option and [](#opt-accounts.email.accounts._name_.jmap.host) are specified,
          `host` is preferred by applications when establishing a
          session.
        '';
      };
    };
  };

  smtpModule = types.submodule {
    options = {
      host = mkOption {
        type = types.str;
        example = "smtp.example.org";
        description = ''
          Hostname of SMTP server.
        '';
      };

      port = mkOption {
        type = types.nullOr types.port;
        default = null;
        example = 465;
        description = ''
          The port on which the SMTP server listens. If
          `null` then the default port is used.
        '';
      };

      authentication = authenticationOption;

      tls = mkOption {
        type = tlsModule;
        default = { };
        description = ''
          Configuration for secure connections.
        '';
      };
    };
  };

  ewsModule = types.submodule {
    options = {
      host = mkOption {
        type = types.str;
        example = "ews.example.org";
        description = ''
          Hostname of EWS server.
        '';
      };
      serviceDescriptionURL = mkOption {
        type = types.str;
        example = "https://ews.example.org/ews/exchange.asmx";
        description = ''
          URL to EWS service description.
        '';
      };

      authentication = authenticationOption;

      tls = mkOption {
        type = tlsModule;
        default = { };
        description = ''
          Configuration for secure connections.
        '';
      };
    };
  };

  maildirModule = types.submodule (
    { config, ... }:
    {
      options = {
        path = mkOption {
          type = types.str;
          description = ''
            Path to maildir directory where mail for this account is
            stored. This is relative to the base maildir path.
          '';
        };

        absPath = mkOption {
          type = types.path;
          readOnly = true;
          internal = true;
          default = "${cfg.maildirBasePath}/${config.path}";
          description = ''
            A convenience option whose value is the absolute path of
            this maildir.
          '';
        };
      };
    }
  );

  aliasSubmodule =
    { accountConfig, ... }:
    {
      options = {
        name = mkOption {
          type = types.nullOr types.str;
          default = null;
          description = ''
            Friendly name for this alias.
          '';
        };

        realName = mkOption {
          type = types.str;
          example = "John Doe";
          description = "Name displayed when sending mails.";
        };

        userName = mkOption {
          type = types.nullOr types.str;
          default = accountConfig.userName;
          defaultText = lib.literalExpression ''
            # Inherits account configuration
            accountConfig.userName
          '';
          description = ''
            The server username of this alias. This will be used as
            the SMTP, IMAP, and JMAP user name.
          '';
        };

        address = mkOption {
          type = types.strMatching ".*@.*";
          example = "john.doe@example.org";
          description = "The email address of this identity.";
        };

        signature = mkOption {
          type = types.nullOr signatureModule;
          default = accountConfig.signature;
          defaultText = lib.literalExpression ''
            # Inherits account configuration
            accountConfig.signature
          '';
          description = ''
            Signature configuration.
          '';
        };

        gpg = mkOption {
          type = types.nullOr gpgModule;
          default = accountConfig.gpg;
          defaultText = lib.literalExpression ''
            # Inherits account configuration
            accountConfig.gpg
          '';
          description = ''
            GPG configuration.
          '';
        };

        smtp = mkOption {
          type = types.nullOr smtpModule;
          default = accountConfig.smtp;
          defaultText = lib.literalExpression ''
            # Inherits account configuration
            accountConfig.smtp
          '';
          description = ''
            The SMTP configuration to use for this alias.
          '';
        };
      };
    };

  mailAccountOpts =
    { name, config, ... }:
    {
      options = {
        name = mkOption {
          type = types.str;
          readOnly = true;
          description = ''
            Unique identifier of the account. This is set to the
            attribute name of the account configuration.
          '';
        };

        primary = mkOption {
          type = types.bool;
          default = false;
          description = ''
            Whether this is the primary account. Only one account may be
            set as primary.
          '';
        };

        enable = mkOption {
          type = types.bool;
          default = true;
          description = ''
            Whether this account is enabled.  Potentially useful to allow
            setting email configuration globally then enabling or disabling on
            specific systems.
          '';
        };

        flavor = mkOption {
          type = types.enum [
            "davmail"
            "fastmail.com"
            "freecustomdomain.email"
            "gmail.com"
            "mailbox.org"
            "migadu.com"
            "outlook.office365.com-ews"
            "outlook.office365.com"
            "plain"
            "posteo.de"
            "purelymail.com"
            "runbox.com"
            "yandex.com"
          ];
          default = "plain";
          description = ''
            Some email providers have peculiar behavior that require
            special treatment. This option is therefore intended to
            indicate the nature of the provider.

            When this indicates a specific provider then, for example,
            the IMAP, SMTP, and JMAP server configuration may be set
            automatically.

            The [Free Custom Domain Email](https://freecustomdomain.email/)
            flavor uses the full mailbox address as the default username.
            Supply a mail app password through `passwordCommand`.
          '';
        };

        address = mkOption {
          type = types.strMatching ".*@.*";
          example = "jane.doe@example.org";
          description = "The email address of this account.";
        };

        aliases = mkOption {
          description = "Alternative identities of this account.";
          default = [ ];
          example = [
            "webmaster@example.org"
            "admin@example.org"
          ];
          type = types.listOf (
            types.oneOf [
              (types.strMatching ".*@.*")
              (types.submoduleWith {
                modules = [ aliasSubmodule ];
                specialArgs.accountConfig = config;
                shorthandOnlyDefinesConfig = true;
              })
            ]
          );
        };

        realName = mkOption {
          type = types.str;
          example = "Jane Doe";
          description = "Name displayed when sending mails.";
        };

        userName = mkOption {
          type = types.nullOr types.str;
          default = null;
          description = ''
            The server username of this account. This will be used as
            the SMTP, IMAP, and JMAP user name.
          '';
        };

        passwordCommand = mkOption {
          type = types.nullOr (types.either types.str (types.listOf types.str));
          default = null;
          apply = p: if lib.isString p then lib.splitString " " p else p;
          example = "secret-tool lookup email me@example.org";
          description = ''
            A command, which when run writes the account password on
            standard output.

            A string is split on literal spaces into a list of arguments;
            quotes and shell operators are not interpreted during this split.
            An argument containing spaces therefore needs the list form, for
            example `[ "secret-tool" "lookup" "label" "Personal mail" ]`.

            Mail clients differ in how they run that list. aerc, himalaya,
            mbsync, msmtp, and neomutt join it with spaces and hand it to a
            shell, so `Personal mail` reaches those clients as two arguments.
            meli, mujmap, imapnotify, getmail, and offlineimap quote each
            argument. For a command that needs arguments with spaces across
            clients, wrap it in an executable and name that executable here.
          '';
        };

        folders = mkOption {
          type = types.submodule {
            options = {
              inbox = mkOption {
                type = types.str;
                default = "Inbox";
                description = ''
                  Relative path of the inbox mail.
                '';
              };

              sent = mkOption {
                type = types.nullOr types.str;
                default = "Sent";
                description = ''
                  Relative path of the sent mail folder.
                '';
              };

              drafts = mkOption {
                type = types.nullOr types.str;
                default = "Drafts";
                description = ''
                  Relative path of the drafts mail folder.
                '';
              };

              trash = mkOption {
                type = types.str;
                default = "Trash";
                description = ''
                  Relative path of the deleted mail folder.
                '';
              };
            };
          };
          default = { };
          description = ''
            Standard email folders.
          '';
        };

        imap = mkOption {
          type = types.nullOr imapModule;
          default = null;
          description = ''
            The IMAP configuration to use for this account.
          '';
        };

        jmap = mkOption {
          type = types.nullOr jmapModule;
          default = null;
          description = ''
            The JMAP configuration to use for this account.
          '';
        };

        signature = mkOption {
          type = signatureModule;
          default = { };
          description = ''
            Signature configuration.
          '';
        };

        gpg = mkOption {
          type = types.nullOr gpgModule;
          default = null;
          description = ''
            GPG configuration.
          '';
        };

        smtp = mkOption {
          type = types.nullOr smtpModule;
          default = null;
          description = ''
            The SMTP configuration to use for this account.
          '';
        };

        ews = mkOption {
          type = types.nullOr ewsModule;
          default = null;
          description = ''
            The EWS configuration to use for this account.
          '';
        };

        maildir = mkOption {
          type = types.nullOr maildirModule;
          defaultText = {
            path = "\${name}";
          };
          description = ''
            Maildir configuration for this account.
          '';
        };
      };

      config = lib.mkMerge [
        {
          inherit name;
          maildir = lib.mkOptionDefault { path = "${name}"; };
        }

        (mkIf (config.flavor == "yandex.com") {
          userName = mkDefault config.address;

          imap = {
            host = "imap.yandex.com";
            port = 993;
            tls.enable = true;
          };

          smtp = {
            host = "smtp.yandex.com";
            port = 465;
            tls.enable = true;
          };
        })

        (mkIf (config.flavor == "outlook.office365.com") {
          userName = mkDefault config.address;

          imap = {
            host = "outlook.office365.com";
            port = 993;
            tls.enable = true;
          };

          smtp = {
            host = "smtp.office365.com";
            port = 587;
            tls = {
              enable = true;
              useStartTls = true;
            };
          };
        })

        (mkIf (config.flavor == "outlook.office365.com-ews") {
          userName = mkDefault config.address;

          ews = {
            host = "outlook.office365.com";
            serviceDescriptionURL = "https://outlook.office365.com/EWS/Exchange.asmx";
            authentication = "xoauth2";
            tls.enable = true;
          };
        })

        (mkIf (config.flavor == "fastmail.com") {
          userName = mkDefault config.address;

          imap = {
            host = "imap.fastmail.com";
            port = 993;
          };

          smtp = {
            host = "smtp.fastmail.com";
            port = if config.smtp.tls.useStartTls then 587 else 465;
          };

          jmap = {
            host = "fastmail.com";
            sessionUrl = "https://jmap.fastmail.com/.well-known/jmap";
          };
        })

        (mkIf (config.flavor == "mailbox.org") {
          userName = mkDefault config.address;
          folders.inbox = mkDefault "INBOX";
          imap = {
            host = "imap.mailbox.org";
            port = 993;
          };
          smtp = {
            host = "smtp.mailbox.org";
            port = 465;
          };
        })

        (mkIf (config.flavor == "migadu.com") {
          userName = mkDefault config.address;

          imap = {
            host = "imap.migadu.com";
            port = 993;
          };

          smtp = {
            host = "smtp.migadu.com";
            port = 465;
          };
        })

        (mkIf (config.flavor == "freecustomdomain.email") {
          userName = mkDefault config.address;

          imap = {
            host = "mail.freecustomdomain.email";
            port = 993;
          };

          smtp = {
            host = "mail.freecustomdomain.email";
            port = 465;
          };
        })

        (mkIf (config.flavor == "gmail.com") {
          userName = mkDefault config.address;

          imap = {
            host = "imap.gmail.com";
            port = 993;
          };

          smtp = {
            host = "smtp.gmail.com";
            port = if config.smtp.tls.useStartTls then 587 else 465;
          };
        })

        (
          let
            tls.enable = true;
            host = "posteo.de";
          in
          mkIf ("posteo.de" == config.flavor) {
            userName = mkDefault config.address;
            imap = {
              inherit host tls;
              port = 993;
            };
            smtp = {
              inherit host tls;
              port = 465;
            };
          }
        )

        (mkIf (config.flavor == "purelymail.com") {
          userName = mkDefault config.address;

          imap = {
            host = "imap.purelymail.com";
            port = 993;
          };

          smtp = {
            host = "smtp.purelymail.com";
            port = if config.smtp.tls.useStartTls then 587 else 465;
          };
        })

        (mkIf (config.flavor == "runbox.com") {
          imap = {
            host = "mail.runbox.com";
            port = 993;
          };

          smtp = {
            host = "mail.runbox.com";
            port = if config.smtp.tls.useStartTls then 587 else 465;
          };
        })

        (mkIf (config.flavor == "davmail") {
          imap = {
            host = "localhost";
            port = 1143;
            authentication = "login";
          };
          smtp = {
            host = "localhost";
            port = 1025;
            tls.enable = false;
            authentication = "plain";
          };
        })
      ];
    };

in
{
  options.accounts.email = {
    certificatesFile = mkOption {
      type = types.nullOr types.path;
      default = "/etc/ssl/certs/ca-certificates.crt";
      description = ''
        Path to default file containing certificate authorities that
        should be used to validate the connection authenticity. This
        path may be overridden on a per-account basis.
      '';
    };

    maildirBasePath = mkOption {
      type = types.str;
      default = "${config.home.homeDirectory}/Maildir";
      defaultText = "Maildir";
      apply = p: if lib.hasPrefix "/" p then p else "${config.home.homeDirectory}/${p}";
      description = ''
        The base directory for account maildir directories. May be a
        relative path (e.g. the user setting this value as "MyMaildir"),
        in which case it is relative the home directory (e.g. resulting
        in "~/MyMaildir").
      '';
    };

    accounts = mkOption {
      type = types.attrsOf (types.submodule mailAccountOpts);
      default = { };
      description = "List of email accounts.";
    };
  };

  config = mkIf (enabledAccounts != { }) {
    assertions = [
      (
        let
          primaries = lib.catAttrs "name" (lib.filter (a: a.primary) (lib.attrValues enabledAccounts));
        in
        {
          assertion = lib.length primaries == 1;
          message =
            "Must have exactly one primary mail account but found "
            + toString (lib.length primaries)
            + lib.optionalString (lib.length primaries > 1) (", namely " + lib.concatStringsSep ", " primaries);
        }
      )
    ];
  };
}
