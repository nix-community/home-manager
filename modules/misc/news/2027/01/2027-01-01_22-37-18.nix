{ pkgs, ... }:
{
  time = "2027-01-02T04:37:18+00:00";
  condition = pkgs.stdenv.hostPlatform.isLinux;
  message = ''
    The `services.redshift` module has been removed.

    Nixpkgs removed the `redshift` package because Redshift is unmaintained
    and archived upstream. Consider migrating to `services.gammastep`
    instead.
  '';
}
