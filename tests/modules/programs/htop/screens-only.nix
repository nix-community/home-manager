{
  programs.htop.enable = true;
  programs.htop.screens = [
    {
      name = "Main";
      fields = [
        "PID"
        "USER"
        "PERCENT_CPU"
        "PERCENT_MEM"
        "Command"
      ];
    }
  ];

  nmt.script = ''
    htoprc=home-files/.config/htop/htoprc
    assertFileExists $htoprc
    assertFileContent $htoprc ${./screens-only.txt}
  '';
}
