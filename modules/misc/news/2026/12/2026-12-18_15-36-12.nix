{ config, ... }:
{
  time = "2026-12-18T21:36:12+00:00";
  condition = config.programs.floorp.enable;
  message = ''
    The `programs.floorp.package` option now defaults to `null`.

    Nixpkgs removed `floorp-bin` due to limited maintainer capacity. Home
    Manager still manages Floorp profiles, settings, and extensions, but no
    longer installs Floorp by default. Install Floorp another way, or set
    `programs.floorp.package` to a package that provides it.
  '';
}
