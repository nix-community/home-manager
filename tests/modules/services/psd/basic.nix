{
  services.psd = {
    enable = true;
    browsers = [ "firefox" ];
  };

  nmt.script = ''
    serviceFile=home-files/.config/systemd/user/psd.service
    resyncFile=home-files/.config/systemd/user/psd-resync.service
    timerFile=home-files/.config/systemd/user/psd-resync.timer

    assertFileExists "$serviceFile"
    assertFileRegex "$serviceFile" '^ExecStartPost=.*/bin/profile-sync-daemon resync$'
    assertFileRegex "$serviceFile" '^Wants=psd-resync.timer$'

    assertFileExists "$resyncFile"
    assertFileRegex "$resyncFile" '^BindsTo=psd.service$'
    assertFileNotRegex "$resyncFile" 'WantedBy'

    assertFileExists "$timerFile"
    assertFileRegex "$timerFile" '^OnActiveSec=1h$'
    assertFileRegex "$timerFile" '^OnUnitActiveSec=1h$'
  '';
}
