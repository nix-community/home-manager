modulePath:
{ config, lib, ... }:

let

  cfg = lib.getAttrFromPath modulePath config;

  firefoxMockOverlay = import ../setup-firefox-mock-overlay.nix modulePath;

in
{
  imports = [ firefoxMockOverlay ];

  config = lib.mkIf config.test.enableBig (
    {
      test.asserts.warnings.expected = [
        ''
          ${cfg.name} expects profile IDs to be consecutive, starting from 0, but
          no profile has ID 1. It will not find these profiles until
          they are renumbered from 1:
            - second (ID 2)
            - third (ID 20)
        ''
      ];
    }
    // lib.setAttrByPath modulePath {
      enable = true;

      profiles = {
        first.id = 0;
        second.id = 2;
        third.id = 20;
      };
    }
  );
}
