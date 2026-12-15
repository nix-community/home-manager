{
  config,
  lib,
  pkgs,
  ...
}:
{
  time = "2026-12-07T05:46:20+00:00";
  condition =
    pkgs.stdenv.hostPlatform.isDarwin
    && config.programs.nh.clean.enable
    && lib.isString config.programs.nh.clean.extraArgs
    && config.programs.nh.clean.extraArgs != "";
  message = ''
    On macOS, string values of 'programs.nh.clean.extraArgs' are now split
    on spaces before being passed to nh. This makes multi-flag strings work
    with the launchd agent, as they already did with the systemd service.

    Quotes in a string value are not interpreted during this split. If a
    single argument contains spaces, use the list form instead, for example
    `[ "--keep-since" "1 day" ]`.
  '';
}
