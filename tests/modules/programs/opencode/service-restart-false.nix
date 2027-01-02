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
      restartOnChange = false;
      settings.port = 4096;
    };
  };

  assertions = [
    {
      assertion = activation.after == [ "linkGeneration" ];
      message = "The service configuration must be merged after linkGeneration.";
    }
    {
      assertion = !lib.hasInfix "service_before_hash=" activation.data;
      message = "Restart detection must be disabled.";
    }
    {
      assertion = !lib.hasInfix "Would restart the OpenCode background service" activation.data;
      message = "The service must not be restarted.";
    }
    {
      assertion = !lib.hasInfix ''run "$service_opencode_bin" service stop'' activation.data;
      message = "The service must not be stopped.";
    }
  ];
}
