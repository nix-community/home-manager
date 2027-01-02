{
  home.enableNixpkgsReleaseCheck = false;

  test.stubs.neverest = { };

  programs.neverest.enable = true;

  accounts.email.accounts = {
    # mailboxFilters.include combined with protectServer: both live under
    # the `imap.collection` table and must be merged, not overwritten.
    "protected" = {
      primary = true;
      address = "protected@example.com";
      userName = "protected@example.com";
      passwordCommand = "pass protected";
      imap = {
        host = "imap.example.com";
        tls.enable = true;
      };
      neverest = {
        enable = true;
        protectServer = true;
        mailboxFilters.include = [
          "INBOX"
          "Sent"
        ];
      };
    };

    # STARTTLS on both IMAP and SMTP with explicit ports.
    "starttls" = {
      address = "starttls@example.com";
      userName = "starttls@example.com";
      passwordCommand = "pass starttls";
      imap = {
        host = "imap.example.com";
        port = 143;
        tls = {
          enable = true;
          useStartTls = true;
        };
      };
      smtp = {
        host = "smtp.example.com";
        port = 587;
        tls = {
          enable = true;
          useStartTls = true;
        };
      };
      neverest.enable = true;
    };

    # No TLS and no explicit port, plus the exclude branch of mailboxFilters.
    "plaintext" = {
      address = "plaintext@example.com";
      userName = "plaintext@example.com";
      passwordCommand = "pass plaintext";
      imap = {
        host = "imap.example.com";
        tls.enable = false;
      };
      neverest = {
        enable = true;
        mailboxFilters.exclude = [ "Spam" ];
      };
    };
  };

  nmt.script = ''
    assertFileExists home-files/.config/neverest/config.toml
    assertFileContent home-files/.config/neverest/config.toml ${./abstractions-expected.toml}
  '';
}
