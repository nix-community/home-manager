let
  launcherGitPath = "symbols/web/action_key/materialsymbolssharp/action_key_fill1_40px.svg";
  disclosureTriangleGitPath = "symbols/web/arrow_right/materialsymbolssharp/arrow_right_24px.svg";
in
{
  misc.material-icons = {
    enable = true;
    icons = {
      "launcher.svg" = launcherGitPath;
    };
    groups = {
      theme-a = {
        color = "white";
        icons = {
          "launcher.svg" = launcherGitPath;
          "disclosure-triangle.svg" = disclosureTriangleGitPath;
        };
      };
      theme-b = {
        color = "black";
        icons = {
          "disclosure-triangle.svg" = disclosureTriangleGitPath;
        };
      };
    };
    hash = "sha256-Aelq8eAw/cmbTB+j+QDM8XN1qap6aR2UeXuxktuK/rI=";
  };

  test.asserts.assertions.expected = [
    "misc.material-icons: duplicate destination paths found across `icons` and `groups`: disclosure-triangle.svg, launcher.svg."
  ];
}
