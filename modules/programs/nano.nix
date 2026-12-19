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
  meta.maintainers = [ lib.hm.maintainers.lw64 ];

  options = {
    programs.nano = {
      enable = lib.mkEnableOption "nano, a small user-friendly console text editor";

      package = lib.mkPackageOption pkgs "nano" { nullable = true; };

      syntaxHighlight = lib.mkOption {
        type = lib.types.bool;
        default = cfg.package != null;
        defaultText = lib.literalExpression "config.programs.nano.package != null";
        description = ''
          Whether to enable syntax highlighting for various languages
          by including config files from the installed package in the nanorc.
        '';
      };

      extraConfig = lib.mkOption {
        type = lib.types.lines;
        default = "";
        description = ''
          Extra lines that get appended to the user-wide nano configuration.
          ({file}`~/.nanorc`, or {file}`$XDG_CONFIG_HOME/nano/nanorc` if
          {option}`home.preferXdgDirectories` is enabled)
          For available options see {manpage}`nanorc(5)`.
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
    assertions = [
      {
        assertion = cfg.syntaxHighlight -> cfg.package != null;
        message = "programs.nano.syntaxHighlight requires programs.nano.package to provide syntax highlighting config files.";
      }
    ];

    home.packages = lib.mkIf (cfg.package != null) [ cfg.package ];

    home.file.${nanorcFile} =
      let
        withSyntax = (cfg.syntaxHighlight && cfg.package != null);
      in
      lib.mkIf (cfg.extraConfig != "" || withSyntax) {
        text =
          (lib.optionalString withSyntax ''
            # load syntax highlighting files
            include "${cfg.package}/share/nano/*.nanorc"
            include "${cfg.package}/share/nano/extra/*.nanorc"
          '')
          + cfg.extraConfig;
      };
  };
}
