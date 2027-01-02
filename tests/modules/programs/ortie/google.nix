{
  programs.ortie = {
    enable = true;
    settings.accounts.usp = {
      google.enable = true;
      google.tokenFile = "/tokens/usp.json";
      default = true;
    };
    credentials.googleClientId = "1234567890-abc.apps.googleusercontent.com";
    credentials.googleClientSecret = "GOCSPX-topsecret";
  };

  nmt.script = ''
    assertFileExists home-files/.config/ortie/config.toml
    assertFileContent home-files/.config/ortie/config.toml ${./google-expected.toml}
  '';
}
