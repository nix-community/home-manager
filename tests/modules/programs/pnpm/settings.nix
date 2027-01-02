{ pkgs, ... }:

let
  configDir =
    if pkgs.stdenv.hostPlatform.isDarwin then
      "/home/hm-user/Library/Preferences/pnpm"
    else
      "/home/hm-user/.config/pnpm";
  configPath = "home-files${pkgs.lib.removePrefix "/home/hm-user" configDir}/config.yaml";
in
{
  programs.pnpm = {
    enable = true;
    settings = {
      globalBinDir = "/home/hm-user/.pnpm-bin";
      minimumReleaseAge = 4320;
      saveExact = true;
      trustPolicy = "no-downgrade";
    };
  };

  xdg = {
    enable = false;
    configHome = "/home/hm-user/custom-config-home";
  };

  nmt.script = ''
    hmSessVars=home-path/etc/profile.d/hm-session-vars.sh

    assertFileExists '${configPath}'
    assertFileContent '${configPath}' ${builtins.toFile "expected-config.yaml" ''
      %YAML 1.1
      ---
      globalBinDir: /home/hm-user/.pnpm-bin
      minimumReleaseAge: 4320
      saveExact: true
      trustPolicy: no-downgrade
    ''}

    assertFileContains $hmSessVars \
      'export PNPM_CONFIG_HOME="${configDir}"'
    assertFileContains $hmSessVars \
      'export PATH="/home/hm-user/.pnpm-bin''${PATH:+:}$PATH"'
  '';
}
