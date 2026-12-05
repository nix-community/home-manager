{ config, ... }:

{
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    package = config.lib.test.mkStubPackage {
      name = "openssh-gssapi";
      outPath = "@openssh-gssapi@";
    };
  };

  programs.git = {
    enable = true;
    signing = {
      format = "ssh";
      key = "ssh-ed25519 AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA";
      signByDefault = true;
    };
  };

  nmt.script = ''
    assertFileExists home-files/.config/git/config
    assertFileContent home-files/.config/git/config ${./git-with-ssh-package-signer-expected.conf}
  '';
}
