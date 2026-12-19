{ config, ... }:

{
  programs.pnpm = {
    enable = true;
    package = config.lib.test.mkStubPackage { version = "10.34.7"; };
    settings.saveExact = true;
  };

  test.asserts.assertions.expected = [
    "programs.pnpm.settings requires pnpm 11 or later."
  ];
}
