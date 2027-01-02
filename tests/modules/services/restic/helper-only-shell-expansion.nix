{
  systemd.user.enable = false;

  services.restic = {
    enable = true;
    backups.helper-only = {
      repository = "$HOME/backup-`hostname`";
      passwordFile = "$HOME/secrets/toto";
      initialize = true;
    };
    backups.literal = {
      repositoryFile = ./repo;
      passwordCommand = "echo $1";
      rcloneOptions.config = "$HOME/config";
    };
  };

  nmt.script = ''
    helperScript=home-path/bin/restic-helper-only
    assertFileExists $helperScript
    assertFileContains $helperScript 'RESTIC_PASSWORD_FILE="$HOME/secrets/toto"'
    assertFileContains $helperScript 'RESTIC_REPOSITORY="$HOME/backup-\`hostname\`"'
    literal=home-path/bin/restic-literal
    assertFileContains $literal "RESTIC_REPOSITORY_FILE=${./repo}"
    assertFileContains $literal "RESTIC_PASSWORD_COMMAND='echo \$1'"
    assertFileContains $literal "RCLONE_CONFIG='\$HOME/config'"
  '';
}
