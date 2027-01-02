{
  time = "2026-12-23T19:22:36+00:00";
  condition = true;
  message = ''
    You can now import Material Design icons to `.nix-profile/share/icons`.

    misc.material-icons = {
      enable = true;
      icons = {
        "scalable/launcher.svg" = {
          color = "white";
          path = "symbols/web/action_key/materialsymbolssharp/action_key_fill1_40px.svg";
        };
      };
      hash = "sha256-uDJQ0UUBcEqfTri5qHzwUP0fXFIU1mzDAEm5OBtU/pc=";
    };
  '';
}
