let
  message =
    "programs.htop.settings contains legacy top-level screen options "
    + "(sort_key) that make htop add its "
    + "default Main and I/O screens in front of programs.htop.screens. Move them "
    + "into the matching entry of programs.htop.screens, or set "
    + "programs.htop.settings.config_reader_min_version = 3.";
in
{
  programs.htop = {
    enable = true;
    settings = {
      config_reader_min_version = 2;
      sort_key = 46;
    };
    screens = [
      {
        name = "Main";
        fields = "PID Command";
      }
    ];
  };

  test.asserts.assertions.expected = [ message ];
}
