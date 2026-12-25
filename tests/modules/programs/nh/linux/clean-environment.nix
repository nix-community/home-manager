{
  programs.nh = {
    enable = true;
    clean.enable = true;
  };

  # Must be added after the module's PATH, not replace it.
  systemd.user.services.nh-clean.Service.Environment = "FOO=bar";

  nmt.script = ''
    serviceFile=$(normalizeStorePaths home-files/.config/systemd/user/nh-clean.service)

    assertFileContent "$serviceFile" ${./clean-environment.service}
  '';
}
