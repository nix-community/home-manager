{ config, ... }:

{
  programs.opencode = {
    enable = true;
    service.enable = true;
  };

  assertions = [
    {
      assertion = !(config.home.activation ? opencodeServiceSettings);
      message = "An empty OpenCode service configuration must not add an activation step";
    }
  ];
}
