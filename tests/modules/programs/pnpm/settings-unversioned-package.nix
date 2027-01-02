{ pkgs, ... }:

{
  programs.pnpm = {
    enable = true;
    package = pkgs.writeShellScriptBin "pnpm" "";
    settings.saveExact = true;
  };

  xdg.enable = true;

  nmt.script = ''
    assertFileExists home-files/.config/pnpm/config.yaml
  '';
}
