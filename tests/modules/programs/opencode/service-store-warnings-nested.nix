_:

let
  passwordFile = builtins.toFile "opencode-password" "secret";
  environmentFile = builtins.toFile "opencode-environment" "FOO=bar";
in
{
  programs.opencode = {
    enable = true;

    service = {
      enable = true;
      passwordFile = "${toString passwordFile}/secrets/password";
      environmentFile = "${toString environmentFile}/secrets/env";
    };
  };

  test.asserts.warnings.expected = [
    ''
      programs.opencode.service.passwordFile points into the Nix store.
      The password is world-readable there; use a secret manager path
      instead.
    ''
    ''
      programs.opencode.service.environmentFile points into the Nix store.
      Its values are world-readable there; use a secret manager path
      instead.
    ''
  ];
}
