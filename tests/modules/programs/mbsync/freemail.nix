{
  programs.mbsync.enable = true;
  programs.msmtp.enable = true;

  accounts.email.accounts.freemail = {
    primary = true;
    address = "hello@example.org";
    realName = "Example";
    flavor = "freecustomdomain.email";
    passwordCommand = "get-mail-app-password";
    mbsync.enable = true;
    msmtp.enable = true;
  };

  nmt.script = ''
    assertFileRegex home-files/.config/isyncrc '^Host mail[.]freecustomdomain[.]email$'
    assertFileRegex home-files/.config/isyncrc '^Port 993$'
    assertFileRegex home-files/.config/isyncrc '^User hello@example[.]org$'
    assertFileRegex home-files/.config/isyncrc '^TLSType IMAPS$'

    assertFileRegex home-files/.config/msmtp/config '^host mail[.]freecustomdomain[.]email$'
    assertFileRegex home-files/.config/msmtp/config '^port 465$'
    assertFileRegex home-files/.config/msmtp/config '^user hello@example[.]org$'
    assertFileRegex home-files/.config/msmtp/config '^tls on$'
    assertFileRegex home-files/.config/msmtp/config '^tls_starttls off$'
  '';
}
