{
  programs.syft = {
    enable = true;
    settings = {
      check-for-app-update = false;
      format.json.pretty = true;
    };
  };

  nmt.script = ''
    assertFileExists home-files/.config/syft/config.yaml
    assertFileContent home-files/.config/syft/config.yaml ${./basic-configuration.yaml}
  '';
}
