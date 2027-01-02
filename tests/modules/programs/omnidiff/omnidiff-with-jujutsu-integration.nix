{ config, lib, ... }:
{
  programs = {
    jujutsu.enable = true;
    omnidiff = {
      enable = true;
      jujutsu.enable = true;
    };
  };

  nmt.script = ''
    assertFileExists home-files/.config/jj/config.toml
    assertFileContent home-files/.config/jj/config.toml ${builtins.toFile "expected" ''
      [merge-tools.omnidiff]
      diff-args = ["--", "$left", "$right"]
      diff-invocation-mode = "file-by-file"
      program = "${lib.getExe config.programs.omnidiff.package}"

      [ui]
      diff-formatter = "omnidiff"
    ''}
  '';
}
