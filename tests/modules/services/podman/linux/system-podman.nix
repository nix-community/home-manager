{ pkgs, config, ... }:

let
  fakePodman = pkgs.emptyDirectory;
in
{
  imports = [ ./podman-stubs.nix ];
  _module.args.osConfig.virtualisation.podman = {
    enable = true;
    package = fakePodman;
  };
  services.podman.enable = true;

  assertions = break [
    {
      assertion = config.services.podman.package == fakePodman;
      message = "Podman package must be inherited from NixOS config.";
    }
  ];
}
