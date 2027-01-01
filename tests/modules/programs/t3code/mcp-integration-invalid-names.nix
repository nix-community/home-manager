{ config, ... }:

let
  validMaxLen = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";
  tooLong = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";
in
{
  test.asserts.assertions.expected = [
    ''
      programs.t3code: invalid or reserved MCP server names: 1starts-with-digit, UpperCase, ${tooLong}, has.dot, t3-code, t3-code-direct.
      Server names must be 1 to 48 characters matching ^[a-z][a-z0-9_-]*$ and cannot be "t3-code" or "t3-code-direct".
    ''
  ];

  programs.mcp = {
    enable = true;
    servers = {
      "valid_server-1".command = "echo";
      ${validMaxLen}.command = "echo";
      "UpperCase".command = "echo";
      "1starts-with-digit".command = "echo";
      "has.dot".command = "echo";
      ${tooLong}.command = "echo";
      "t3-code".command = "echo";
      "t3-code-direct".command = "echo";
    };
  };

  programs.t3code = {
    enable = true;
    package = config.lib.test.mkStubPackage { };
    enableMcpIntegration = true;
  };
}
