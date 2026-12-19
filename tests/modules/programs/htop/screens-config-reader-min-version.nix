{
  programs.htop = {
    enable = true;
    settings = {
      config_reader_min_version = 3;
      all_branches_collapsed = true;
    };
    screens = [
      {
        name = "Main";
        fields = "PID USER PERCENT_CPU PERCENT_MEM Command";
      }
    ];
  };

  # config_reader_min_version must be written before all_branches_collapsed,
  # which sorts ahead of it alphabetically. Otherwise htop reads the legacy
  # key first and adds its default screens.
  nmt.script = ''
    htoprc=home-files/.config/htop/htoprc
    assertFileExists $htoprc
    assertFileContent $htoprc ${./screens-config-reader-min-version.txt}
  '';
}
