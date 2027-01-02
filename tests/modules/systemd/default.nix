{
  systemd-services = ./services.nix;
  systemd-install = ./install.nix;
  systemd-packages = ./packages.nix;
  systemd-session-variables = ./session-variables.nix;
  systemd-user-config = ./user-config.nix;
  systemd-default-user-config = ./default-user-config.nix;
  systemd-slices = ./slices.nix;
  systemd-timers = ./timers.nix;
  systemd-user-environment-generators = ./user-environment-generators.nix;
}
