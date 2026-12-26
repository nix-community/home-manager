{ pkgs, ... }:
let
  sourceFile = pkgs.writeText "source.fish" ''
    # source fish file
  '';
in
{
  programs.fish = {
    enable = true;

    confD = {
      inline = ''
        # inline fish file
      '';

      text.text = ''
        # text fish file
      '';

      source.source = sourceFile;
    };
  };

  nmt.script = ''
    assertFileExists home-files/.config/fish/conf.d/inline.fish
    assertFileRegex home-files/.config/fish/conf.d/inline.fish '# inline fish file'

    assertFileExists home-files/.config/fish/conf.d/text.fish
    assertFileRegex home-files/.config/fish/conf.d/text.fish '# text fish file'

    assertFileExists home-files/.config/fish/conf.d/source.fish
    assertFileContent home-files/.config/fish/conf.d/source.fish ${sourceFile}
  '';
}
