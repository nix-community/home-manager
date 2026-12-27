# The mermaid renderer pulls mermaid-cli into the wrapped finalPackage: the
# wrapper script on PATH must carry it.
{ config, ... }:

{
  programs.presenterm = {
    enable = true;
    render.mermaid.enable = true;
    package = config.lib.test.mkStubPackage {
      name = "presenterm";
      buildScript = ''
        mkdir -p $out/bin
        touch $out/bin/presenterm
        chmod 755 $out/bin/presenterm
      '';
    };
  };

  nmt.script = ''
    assertFileRegex home-path/bin/presenterm 'mermaid-cli'
  '';
}
