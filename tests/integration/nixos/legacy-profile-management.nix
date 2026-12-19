{ pkgs, ... }:

{
  name = "nixos-legacy-profile-management";
  meta.maintainers = [ pkgs.lib.maintainers.rycee ];

  nodes.machine = {
    imports = [
      # Make the nixpkgs channel available.
      "${pkgs.path}/nixos/modules/installer/cd-dvd/channel.nix"
      # Import the HM NixOS module.
      ../../../nixos
    ];

    system.stateVersion = "24.11";

    users.users.alice = {
      isNormalUser = true;
      uid = 12345;
      password = "foobar";
    };

    specialisation =
      let
        common = { name, ... }: {
          configuration = {
            home-manager = {
              users.alice = {
                home.stateVersion = "24.11";
                home.file.test.text = "testfile ${name}";
              };
            };
          };
        };

        modern = _: {
          imports = [ common ];

          configuration = {
            # Assert that we expect the option to default to false.
            home-manager.enableLegacyProfileManagement = pkgs.lib.mkOptionDefault false;
          };
        };
      in
      {
        inherit modern;

        legacy = _: {
          imports = [ common ];

          configuration = {
            # Force legacy profile management.
            home-manager.enableLegacyProfileManagement = true;
          };
        };

        postmodern = _: {
          imports = [ modern ];

          configuration = {
            home-manager.startAsUserService = true;
          };
        };
      };
  };

  testScript =
    { nodes, ... }:
    let
      legacy = "${nodes.machine.system.build.toplevel}/specialisation/legacy";
      modern = "${nodes.machine.system.build.toplevel}/specialisation/modern";
      postmodern = "${nodes.machine.system.build.toplevel}/specialisation/postmodern";
    in
    ''
      from contextlib import contextmanager

      @contextmanager
      def login_as_alice():
        machine.wait_until_tty_matches("1", "login: ")
        machine.send_chars("alice\n")
        machine.wait_until_tty_matches("1", "Password: ")
        machine.send_chars("foobar\n")
        machine.wait_until_tty_matches("1", "alice\\@machine")

        try:
          yield
        finally:
          machine.send_chars("exit\n")

      start_all()

      machine.wait_for_unit("multi-user.target")

      machine.succeed("${legacy}/bin/switch-to-configuration test >&2")
      machine.wait_for_console_text("Finished Home Manager environment for alice.")

      with subtest("Home Manager file"):
        # The file should be linked with the expected content.
        path = "/home/alice/test"
        machine.succeed(f"test -L {path}")
        actual = machine.succeed(f"cat {path}")
        expected = "testfile legacy"
        assert actual == expected, f"expected {path} to contain {expected}, but got {actual}"

      with subtest("GC root and profile"):
        # There should be a GC root and Home Manager profile and they should point
        # to the same path in the Nix store.
        gcroot = "/home/alice/.local/state/home-manager/gcroots/current-home"
        gcrootTarget = machine.succeed(f"readlink {gcroot}")

        profile = "/home/alice/.local/state/nix/profiles"
        profileTarget = machine.succeed(f"readlink {profile}/home-manager")
        profile1Target = machine.succeed(f"readlink {profile}/{profileTarget}")

        assert gcrootTarget == profile1Target, \
          f"expected GC root and profile to point to same, but pointed to {gcrootTarget} and {profile1Target}"

      with subtest("Switch to new profile management"):
        machine.succeed("${modern}/bin/switch-to-configuration test >&2")
        machine.wait_for_console_text("Finished Home Manager environment for alice.")

        # The file should be linked with the expected content.
        path = "/home/alice/test"
        machine.succeed(f"test -L {path}")
        actual = machine.succeed(f"cat {path}")
        expected = "testfile modern"
        assert actual == expected, f"expected {path} to contain {expected}, but got {actual}"

      with subtest("Switch back to old profile management"):
        machine.succeed("${legacy}/bin/switch-to-configuration test >&2")
        machine.wait_for_console_text("Finished Home Manager environment for alice.")

        # The file should be linked with the expected content.
        path = "/home/alice/test"
        machine.succeed(f"test -L {path}")
        actual = machine.succeed(f"cat {path}")
        expected = "testfile legacy"
        assert actual == expected, f"expected {path} to contain {expected}, but got {actual}"

      with subtest("Switch back to profile management with systemd user service implementation"):
        machine.succeed("${postmodern}/bin/switch-to-configuration test >&2")

        with login_as_alice():
          machine.wait_for_console_text("Finished Home Manager environment for alice.")

          # The file should be linked with the expected content.
          path = "/home/alice/test"
          machine.succeed(f"test -L {path}")
          actual = machine.succeed(f"cat {path}")
          expected = "testfile postmodern"
          assert actual == expected, f"expected {path} to contain {expected}, but got {actual}"
    '';
}
