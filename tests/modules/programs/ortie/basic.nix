{
  programs.ortie = {
    enable = true;
    settings = {
      default-account = "usp";
      accounts.usp.default = true;
    };
  };

  nmt.script = ''
    assertFileExists home-files/.config/ortie/config.toml
    assertFileContent home-files/.config/ortie/config.toml ${./basic-expected.toml}
  '';
}
