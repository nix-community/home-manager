{ config, pkgs, ... }:

{
  time = "2026-12-27T19:19:02+00:00";
  condition = config.programs.zapfast.enable && pkgs.stdenv.hostPlatform.isLinux;
  message = ''
    ZapFast can be configured to automatically start on login via the
    `programs.zapfast.autostart` option.
  '';
}
