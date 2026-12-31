{
  systemd.user.services.test-service = {
    Service.ExecStart = "/some/exec/start/command";

    Install = {
      WantedBy = [ "wanting.target" ];
      RequiredBy = [ "requiring.target" ];
      UpheldBy = [
        "upholding-a.target"
        "upholding-b.target"
      ];
    };
  };

  nmt.script = ''
    unitDir=home-files/.config/systemd/user
    assertFileExists $unitDir/test-service.service

    for link in \
      wanting.target.wants \
      requiring.target.requires \
      upholding-a.target.upholds \
      upholding-b.target.upholds
    do
      assertLinkExists $unitDir/$link/test-service.service
      assertFileContent $unitDir/$link/test-service.service \
        "$TESTED/$unitDir/test-service.service"
    done
  '';
}
