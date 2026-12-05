{
  imports = [ ./common.nix ];

  nmt.script = ''
    units=home-files/.config/systemd/user
    assertFileContent $(normalizeStorePaths $units/lakefs-sync.service) ${./expected.service}
    assertFileContent $units/lakefs-sync.timer ${./expected.timer}
    assertLinkExists $units/timers.target.wants/lakefs-sync.timer
  '';
}
