{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.nano;

  nanorcFile =
    if config.home.preferXdgDirectories then
      "${config.xdg.configHome}/nano/nanorc"
    else
      "${config.home.homeDirectory}/.nanorc";
in
{
  options = {
    programs.nano = {
      enable = lib.mkEnableOption "nano, a small user-friendly console text editor";

      package = lib.mkPackageOption pkgs "nano" { nullable = true; };

      syntaxHighlight = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to enable syntax highlight for various languages.";
      };

      nanorc = lib.mkOption {
        type = lib.types.lines;
        default = "";
        description = ''
          The system-wide nano configuration.
          See {manpage}`nanorc(5)`.
        '';
        example = ''
          set nowrap
          set tabstospaces
          set tabsize 2
        '';
      };
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = lib.mkIf (cfg.package != null) [ cfg.package ];

    home.file.${nanorcFile} = lib.mkIf (cfg.nanorc != { } || cfg.syntaxHighlight) {
      text =
        let
          root = if (cfg.package != null) then "${cfg.package}" else "/usr";
        in
        (lib.optionalString cfg.syntaxHighlight ''
          # load syntax highlighting files
          include "${root}/share/nano/*.nanorc"
          include "${root}/share/nano/extra/*.nanorc"
        '')
        + cfg.nanorc;
    };
  };
}
