{
  programs.scooter = {
    enable = true;

    settings = {
      editor_open = {
        command = "vi %file +%line";
        exit = false;
      };
      preview = {
        syntax_highlighting = true;
        syntax_highlighting_theme = "base16-eighties.dark";
        wrap_text = false;
      };
      search = {
        disable_prepopulated_fields = true;
        interpret_escape_sequences = false;
      };
      keys = {
        general = {
          quit = "C-c";
          reset = "C-r";
          show_help_menu = "C-h";
        };
      };
    };
  };

  test.stubs.scooter.name = "scooter";

  mnt.script =
    let
      configFile = "home-files/.config/scooter/config.toml";
    in
    ''
      assertFileExists "${configFile}"
      assertFileContent "${configFile}" ${./expected-settings.toml}
    '';
}
