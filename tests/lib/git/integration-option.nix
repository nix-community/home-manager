{ lib, ... }:
let
  inherit (lib.hm.git) mkGitIntegrationOption;

  basic = mkGitIntegrationOption "foo" { };

  custom = mkGitIntegrationOption "foo" {
    default = true;
    defaultText = "custom default";
    example = false;
    extraDescription = "When enabled, foo will be configured as Git's merge tool.";
  };
in
{
  assertions = [
    {
      assertion = lib.isOption basic && basic.type.name == "bool";
      message = "The helper must produce a boolean option.";
    }
    {
      assertion = !basic.default && basic.example;
      message = "Git integration must be disabled by default.";
    }
    {
      assertion = !(basic ? defaultText);
      message = "The default text must be omitted unless supplied.";
    }
    {
      assertion = basic.description == "Whether to enable Git integration for foo.";
      message = "The description must name the program.";
    }
    {
      assertion = custom.default && !custom.example && custom.defaultText == "custom default";
      message = "The default, default text, and example must be configurable.";
    }
    {
      assertion =
        custom.description
        == "Whether to enable Git integration for foo.\n\nWhen enabled, foo will be configured as Git's merge tool.";
      message = "The extra description must follow in its own paragraph.";
    }
  ];
}
