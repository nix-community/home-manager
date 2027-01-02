{
  home.enableNixpkgsReleaseCheck = false;

  test.stubs.neverest = { };

  programs.neverest = {
    enable = true;
    settings = {
      contact.merger = "tcard merge {base} {local} {remote} --output {output}";
      accounts = {
        # Overrides a value generated from accounts.email and adds a key the
        # account options do not cover.
        example.imap = {
          server = "imap.example.com:1993";
          id.auto = true;
        };
        # An account neverest syncs that accounts.email does not declare.
        contacts.carddav.server = "dav.example.com";
      };
    };
  };

  accounts.email.accounts."example" = {
    primary = true;
    address = "user@example.com";
    userName = "user@example.com";
    passwordCommand = "pass example";
    imap = {
      host = "imap.example.com";
      tls.enable = true;
    };
    neverest.enable = true;
  };

  nmt.script = ''
    assertFileExists home-files/.config/neverest/config.toml
    assertFileContent home-files/.config/neverest/config.toml ${./settings-expected.toml}
  '';
}
