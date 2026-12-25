{
  programs.mcp = {
    enable = true;
    servers = {
      everything = {
        command = "npx";
        args = [
          "-y"
          "@modelcontextprotocol/server-everything"
        ];
      };
      context7 = {
        url = "https://mcp.context7.com/mcp";
        headers = {
          CONTEXT7_API_KEY = "{env:CONTEXT7_API_KEY}";
        };
      };
      extended-http = {
        url = "https://extended.example.com/mcp";
        headers.X-Shared = "1";
      };
      extended-stdio = {
        command = "npx";
        args = [ "extended-server" ];
      };
      file-env = {
        command = "npx";
        args = [ "shared-argument" ];
        env = {
          LITERAL = "shared";
          OVERRIDDEN.file = "/run/secrets/overridden";
          SECRET.file = "/run/secrets/secret";
        };
      };
      to-http = {
        command = "old-command";
        args = [ "--stdio" ];
      };
      to-stdio = {
        url = "https://old.example.com/mcp";
        headers.X-Old = "1";
      };
    };
  };

  programs.codex = {
    enable = true;
    enableMcpIntegration = true;
    settings = {
      model = "gpt-5-codex";
      mcp_servers = {
        custom-server = {
          url = "http://localhost:3000/mcp";
          enabled = true;
          enabled_tools = [
            "open"
            "screenshot"
          ];
        };
        everything = {
          command = "final-command";
          enabled = false;
          tool_timeout_sec = 45;
        };
        extended-http = {
          enabled = false;
          http_headers.X-Extra = "1";
        };
        extended-stdio = {
          enabled_tools = [ ];
          env_vars = [ "SOME_TOKEN" ];
        };
        file-env = {
          args = [ "final-argument" ];
          env.OVERRIDDEN = "final";
        };
        to-http.url = "https://new.example.com/mcp";
        to-stdio.command = "new-command";
      };
    };
  };

  nmt.script = ''
    configFile=home-files/.codex/config.toml
    assertFileExists $configFile
    assertFileContent "$(normalizeStorePaths $configFile)" \
      ${./mcp-integration-with-override.toml}

    wrapper=$(sed -n 's|^command = "\(/nix/store/.*-mcp-file-env-wrapper\)"$|\1|p' \
      "$(_abs $configFile)")
    assertFileContains "$wrapper" 'if SECRET=$(cat /run/secrets/secret); then'
    assertFileNotRegex "$wrapper" 'OVERRIDDEN'
    assertFileContains "$wrapper" 'exec npx final-argument'
  '';
}
