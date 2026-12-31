{ lib, pkgs, ... }:

{
  services.radicle.node = {
    enable = true;
    lazy.enable = true;
  };

  # programs.radicle is enabled too and runs `rad config` at build time.
  test.stubs.radicle-node = {
    buildScript = ''
      mkdir -p "$out/bin"
      cat > "$out/bin/rad" << 'EOF'
      #!/bin/sh
      # Stub rad command that does nothing
      exit 0
      EOF
      chmod +x "$out/bin/rad"
    '';
  };

  test.asserts.assertions.expected = [
    (lib.hm.assertions.assertPlatform "services.radicle" pkgs lib.platforms.linux).message
  ];
}
