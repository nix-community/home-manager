{ config, pkgs, ... }:
{
  time = "2026-12-23T11:49:14+00:00";
  condition = pkgs.stdenv.hostPlatform.isDarwin && config.programs.omniwm.enable;
  message = ''
    The 'programs.omniwm.settings' option now writes 'settings.luau'
    when 'programs.omniwm.package' is OmniWM 0.9.0 or later, since
    OmniWM replaced 'settings.toml' with Luau settings in that release.
    Older packages keep getting 'settings.toml'.

    OmniWM 0.9.0 also retired or moved some settings, and it cannot load
    a 'settings.luau' that contains unknown settings. Home Manager does
    not check for these, so remove retired settings from
    'programs.omniwm.settings' when migrating.

    If you set 'programs.omniwm.settings' to a path, make sure the file
    matches the format for your OmniWM version. OmniWM only converts an
    existing 'settings.toml' when 'settings.luau' is missing.
  '';
}
