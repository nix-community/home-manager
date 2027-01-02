{
  time = "2026-12-02T19:30:00+00:00";
  condition = true;
  message = ''
    New modules are available: 'programs.lakectl' and
    'services.lakefs-sync'.

    lakectl is the command-line client for lakeFS, which versions data
    the way Git versions code. The service keeps folders in step with a
    lakeFS branch, both ways or as a one-way backup: each machine
    commits what changed on its own branch and merges it, keeping both
    versions of a file two machines changed, and falls back across
    several routes to the server. Runs can be limited in time, resuming
    where they stopped; a folder can be an archive that only ever adds;
    and local files a sync removes are kept in a trash for a while.
  '';
}
