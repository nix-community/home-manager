{
  programs.dux-shell = {
    enable = true;

    settings = {
      theme = "dark";
      dynamicTheming = true;
    };

    session = {
      isLightMode = false;
    };

    clipboardSettings = {
      maxHistory = 25;
      maxEntrySize = 5242880;
      autoClearDays = 1;
      clearAtStartup = true;
      disabled = false;
      disableHistory = false;
      disablePersist = true;
    };
  };

  nmt.script = ''
    assertFileContent home-files/.config/dms/settings.json \
      ${./settings.json}

    assertFileContent home-files/.local/state/dms/session.json \
      ${./session.json}

    assertFileContent home-files/.config/dms/clsettings.json \
      ${./clsettings.json}
  '';
}
