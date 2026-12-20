{
  systemd.user.enable = false;

  services.restic = {
    enable = true;
    backups.helper-only = {
      repository = "/mnt/backup-hdd";
      passwordFile = "$HOME/secrets/toto";
      initialize = true;
    };
  };

  nmt.script = ''
    helperScript=home-path/bin/restic-helper-only
    assertFileExists $helperScript
    assertFileContains $helperScript 'RESTIC_PASSWORD_FILE="$HOME/secrets/toto"'
    assertFileContains $helperScript 'RESTIC_REPOSITORY="/mnt/backup-hdd"'
  '';
}
