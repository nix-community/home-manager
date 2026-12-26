{
  home.enableNixpkgsReleaseCheck = false;

  test.stubs.neverest = { };

  programs.neverest.enable = true;

  accounts.email.accounts = {
    "example" = {
      primary = true;
      address = "user@example.com";
      userName = "user@example.com";
      passwordCommand = "hiq -dF password proto=imaps host=imap.example.com";
      imap = {
        host = "imap.example.com";
        port = 993;
        tls.enable = true;
      };
      smtp = {
        host = "smtp.example.com";
        tls.enable = true;
      };

      neverest = {
        enable = true;
        connections = 3;
      };
    };

    "work" = {
      address = "work@work.com";
      userName = "work@work.com";
      passwordCommand = [
        "pass"
        "show"
        "email/work"
      ];
      imap = {
        host = "imap.work.com";
        tls.enable = true;
      };

      neverest = {
        enable = true;
        since = "6mo";
        extraConfig = {
          store.purge-after = "90d";
        };
      };
    };

    # An account with neverest disabled to double-check filtering
    "ignored" = {
      address = "ignored@domain.com";
      neverest.enable = false;
    };
  };

  nmt.script = ''
    assertFileExists home-files/.config/neverest/config.toml
    assertFileContent home-files/.config/neverest/config.toml ${./neverest-expected.toml}
    assertPathNotExists "home-files/Library/Application Support/neverest/config.toml"
  '';
}
