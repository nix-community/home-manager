{
  imports = [ ../../accounts/email-test-accounts.nix ];
  programs.meli = {
    enable = true;
    checkConfig = false;
    settings = {
      shortcuts = {
        general = {
          scroll_up = "k";
          scroll_down = "j";
        };
      };
    };
  };
  accounts.email.accounts = {
    "hm@example.com" = {
      meli = {
        enable = true;
        settings = {
          listing.index_style = "compact";
        };
      };
      smtp.port = 1848;
    };
    jmap-account = {
      address = "hm@jmap.invalid";
      userName = "home.manager.jr";
      realName = "H. M. Test Jr.";
      passwordCommand = "password-command 2";
      jmap.host = "jmap.invalid";
      meli = {
        enable = true;
      };
    };
    jmap-account-oauth = {
      address = "hm@jmap.invalid";
      userName = "home.manager.jr";
      realName = "H. M. Test Jr.";
      passwordCommand = "password-command 2";
      jmap = {
        host = "jmap.invalid";
        useOauth = true;
      };
      meli = {
        enable = true;
      };
    };
    fastmail-account = {
      address = "hm@jmap.invalid";
      userName = "home.manager.jr";
      realName = "H. M. Test Jr.";
      flavor = "fastmail.com";
      passwordCommand = "password-command 2";
      meli = {
        enable = true;
      };
    };
  };

  nmt.script = ''
        assertFileExists home-files/.config/meli/config.toml
    		assertFileContent home-files/.config/meli/config.toml ${./expected.toml}
    	'';
}
