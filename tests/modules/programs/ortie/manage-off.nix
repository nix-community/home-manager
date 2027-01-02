# The rendered configuration may carry OAuth credentials, so users who
# template it through a secret management solution opt out of the module
# installing it.
{
  programs.ortie = {
    enable = true;
    manageConfig = false;
    settings.accounts.usp.google = {
      enable = true;
      tokenFile = "/tokens/usp.json";
    };
    credentials.googleClientId = "cid";
    credentials.googleClientSecret = "secret";
  };

  nmt.script = ''
    assertPathNotExists home-files/.config/ortie/config.toml
  '';
}
