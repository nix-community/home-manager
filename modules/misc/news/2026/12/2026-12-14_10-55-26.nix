{ pkgs, ... }:
{
  time = "2026-12-14T10:55:26+00:00";
  condition = pkgs.stdenv.hostPlatform.isDarwin;
  message = ''
    A new option 'launchd.agents.<name>.environmentFiles' is available on
    darwin.

    It loads environment variables from files when the agent starts, using
    execline's envfile(1), so secrets do not have to be copied into the Nix
    store. Prefix a path with '-' to ignore it if the file may not exist.
  '';
}
