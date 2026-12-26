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
    package = null;

    service = {
      enable = true;
      settings.disabled = true;
    };
  };

  assertions = [
    {
      assertion = lib.hasInfix "service_opencode_bin=opencode" activation.data;
      message = "Without a package, activation must use opencode from PATH.";
    }
    {
      assertion = lib.hasInfix ''elif ! command -v "$service_opencode_bin"'' activation.data;
      message = "Stopping must check that the binary is available.";
    }
    {
      assertion = lib.hasInfix ''run "$service_opencode_bin" service stop'' activation.data;
      message = "A disabled service must be stopped.";
    }
  ];
}
