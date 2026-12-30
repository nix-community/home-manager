{
  accounts.email.accounts = {
    # native Gmail backend: no implicit Maildir may be added, himalaya would prefer it over gmail
    native = {
      primary = true;
      address = "alice@example.invalid";
      userName = "alice";
      realName = "Example";
      himalaya.enable = true;
      himalaya.settings.gmail.auth.token.command = [ "false" ];
    };

    # explicitly configured Maildir is kept
    explicit = {
      address = "bob@example.invalid";
      userName = "bob";
      realName = "Example";
      himalaya.enable = true;
      himalaya.settings.maildir.root = "/srv/mail/bob";
    };
  };

  programs.himalaya = {
    enable = true;
  };

  nmt.script = ''
    assertFileExists home-files/.config/himalaya/config.toml
    assertFileContent home-files/.config/himalaya/config.toml ${./native-expected.toml}
  '';
}
