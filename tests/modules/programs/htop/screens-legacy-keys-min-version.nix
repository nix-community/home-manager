{
  programs.htop = {
    enable = true;
    settings = {
      config_reader_min_version = 3;
      sort_key = 46;
    };
    screens = [
      {
        name = "Main";
        fields = "PID Command";
      }
    ];
  };

  # With config_reader_min_version >= 3 legacy keys are accepted, so no
  # assertion fires and the file is generated.
  nmt.script = ''
    htoprc=home-files/.config/htop/htoprc
    assertFileExists $htoprc
    assertFileContent $htoprc ${./screens-legacy-keys-min-version.txt}
  '';
}
