{ config, ... }:
{
  time = "2026-11-30T16:42:38+00:00";
  condition = config.programs.nushell.enable;
  message = ''
    A new module is available: 'programs.nushell.autoload'.
    Use it to load nushell modules to loaded by nushell that are not part of the main config.
  '';
}
