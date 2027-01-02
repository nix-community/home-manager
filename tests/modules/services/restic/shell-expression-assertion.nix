{
  services.restic = {
    enable = true;
    backups.literal = {
      repository = "/mnt/backup-hdd";
      passwordCommand = "echo $1";
      rcloneOptions.config = "$HOME/`literal`";
    };
    backups.local-backup = {
      repository = "/mnt/backup-hdd";
      # ShellCheck does not flag `$-` in single quotes, so the assertion
      # fixture can still build its helper script.
      passwordFile = "$-foo";
      initialize = true;
    };
  };

  test.asserts.assertions.expected = [
    ''
      services.restic.backups.local-backup: Please use a nix string interpolation such as "''${config.home.homeDirectory}" or "''${config.xdg.configHome}" as bash expressions aren't supported when generating both the helper script and the systemd service.
    ''
  ];
}
