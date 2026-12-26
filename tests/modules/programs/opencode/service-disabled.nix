{
  config,
  lib,
  ...
}:
let
  activation = config.home.activation.opencodeServiceSettings;
in
{
  programs.opencode = {
    enable = true;

    service = {
      enable = true;
      settings.disabled = true;
    };
  };

  assertions = [
    {
      assertion = activation.after == [ "linkGeneration" ];
      message = "The service configuration must be merged after linkGeneration.";
    }
    {
      assertion = lib.hasInfix ''run "$service_opencode_bin" service stop'' activation.data;
      message = "A disabled service must be stopped.";
    }
    {
      assertion = !lib.hasInfix "service_before_hash=" activation.data;
      message = "A disabled service must not be restarted.";
    }
  ];
}
