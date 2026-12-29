{ pkgs, ... }:

let
  dummyPkg = pkgs.hello;
in
{
  services.radicle.node = {
    enable = true;
    environment = {
      OMITTED_NULL = null;
      STR_VAL = "hello";
      PATH_VAL = ./default.nix;
      PACKAGE_VAL = dummyPkg;
    };
  };

  test.stubs.radicle-node = {
    buildScript = ''
      mkdir -p "$out/bin"
      cat > "$out/bin/rad" << 'EOF'
      #!/bin/sh
      exit 0
      EOF
      chmod +x "$out/bin/rad"
    '';
  };

  nmt.script =
    let
      serviceFile = "home-files/.config/systemd/user/radicle-node.service";
    in
    ''
      assertFileContains ${serviceFile} "Environment=PACKAGE_VAL=${dummyPkg}"
      assertFileContains ${serviceFile} "Environment=PATH_VAL=${./default.nix}"
      assertFileContains ${serviceFile} "Environment=STR_VAL=hello"
      assertFileContains ${serviceFile} "Environment=PATH=${pkgs.gitMinimal}/bin"
      assertFileNotRegex ${serviceFile} 'OMITTED_NULL'
    '';
}
