{ lib }:

{
  # Produces a boolean option that toggles the Git integration of the program
  # called name.
  # Example:
  #   enableGitIntegration = lib.hm.git.mkGitIntegrationOption "foo" {
  #     extraDescription = "When enabled, foo will be configured as Git's merge tool.";
  #   };
  mkGitIntegrationOption =
    name:
    {
      default ? false,
      defaultText ? null,
      example ? true,
      extraDescription ? "",
    }:
    lib.mkOption (
      {
        inherit default example;
        type = lib.types.bool;
        description = "Whether to enable Git integration for ${name}.${
          lib.optionalString (extraDescription != "") ("\n\n" + extraDescription)
        }";
      }
      // lib.optionalAttrs (defaultText != null) { inherit defaultText; }
    );

  diffPagerConfig = pagerCommand: {
    pager = lib.genAttrs [
      "diff"
      "log"
      "show"
    ] (_: pagerCommand);
  };
}
