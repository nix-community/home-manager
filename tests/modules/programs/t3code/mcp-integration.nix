{
  config,
  lib,
  pkgs,
  ...
}:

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
        env = {
          Z_VAR = "last";
          A_VAR = "first";
        };
      };
      context7 = {
        url = "https://mcp.context7.com/mcp";
        headers = {
          X-Custom = "value";
          Authorization = "Bearer token";
        };
        enabled = true;
      };
      secret-stdio = {
        command = "my-mcp";
        args = [
          "--flag"
          "value"
        ];
        env = {
          LITERAL = "visible";
          API_TOKEN.file = "/run/secrets/api_token";
        };
      };
      disabled-server = {
        command = "echo";
        args = [ "test" ];
        disabled = true;
      };
    };
  };

  programs.t3code = {
    enable = true;
    package = config.lib.test.mkStubPackage { };
    enableMcpIntegration = true;
    userSettings.mcpServers.context7.transport.url = "https://override.example.com/mcp";
  };

  home.homeDirectory = lib.mkForce "/@TMPDIR@/hm-user";

  nmt.script =
    let
      preexistingSettings = builtins.toFile "preexisting-settings.json" ''
        {
          "enableAssistantStreaming": false,
          "mcpServers": {
            "everything": {
              "enabled": false,
              "transport": {
                "type": "stdio",
                "command": "old-npx",
                "args": ["--old"],
                "env": []
              }
            },
            "ui-oauth": {
              "enabled": true,
              "oauth": {
                "clientId": "oauth-client-123"
              },
              "transport": {
                "type": "http",
                "url": "https://oauth.example.com/mcp",
                "headers": []
              }
            }
          }
        }
      '';

      expectedSettingsTemplate = builtins.toFile "expected-settings.json" ''
        {
          "enableAssistantStreaming": false,
          "mcpServers": {
            "context7": {
              "enabled": true,
              "transport": {
                "headers": [
                  {
                    "name": "Authorization",
                    "sensitive": false,
                    "value": "Bearer token"
                  },
                  {
                    "name": "X-Custom",
                    "sensitive": false,
                    "value": "value"
                  }
                ],
                "type": "http",
                "url": "https://override.example.com/mcp"
              }
            },
            "disabled-server": {
              "enabled": false,
              "transport": {
                "args": [
                  "test"
                ],
                "command": "echo",
                "env": [],
                "type": "stdio"
              }
            },
            "everything": {
              "enabled": true,
              "transport": {
                "args": [
                  "-y",
                  "@modelcontextprotocol/server-everything"
                ],
                "command": "npx",
                "env": [
                  {
                    "name": "A_VAR",
                    "sensitive": false,
                    "value": "first"
                  },
                  {
                    "name": "Z_VAR",
                    "sensitive": false,
                    "value": "last"
                  }
                ],
                "type": "stdio"
              }
            },
            "secret-stdio": {
              "enabled": true,
              "transport": {
                "args": [],
                "command": "@WRAPPER@",
                "env": [
                  {
                    "name": "LITERAL",
                    "sensitive": false,
                    "value": "visible"
                  }
                ],
                "type": "stdio"
              }
            },
            "ui-oauth": {
              "enabled": true,
              "oauth": {
                "clientId": "oauth-client-123"
              },
              "transport": {
                "headers": [],
                "type": "http",
                "url": "https://oauth.example.com/mcp"
              }
            }
          }
        }
      '';

      settingsPath = ".t3/userdata/settings.json";
      settingsActivation = pkgs.writeScript "settings-activation" config.home.activation.t3codeSettingsActivation.data;
    in
    assert config.home.activation.t3codeSettingsActivation.after == [ "linkGeneration" ];
    assert !(config.home.activation ? t3codeImmutableConfig);
    ''
      assertPathNotExists "home-files/${settingsPath}"

      export HOME=$TMPDIR/hm-user

      mkdir -p "$HOME/.t3/userdata"
      cat ${preexistingSettings} > "$HOME/${settingsPath}"

      substitute ${settingsActivation} "$TMPDIR/settings-activate" --subst-var TMPDIR
      chmod +x "$TMPDIR/settings-activate"
      "$TMPDIR/settings-activate"

      wrapperPath=$(${lib.getExe pkgs.jq} -r '.mcpServers["secret-stdio"].transport.command' "$HOME/${settingsPath}")
      case "$wrapperPath" in
        /nix/store/*-mcp-secret-stdio-wrapper) ;;
        *) fail "unexpected wrapper path: $wrapperPath" ;;
      esac
      test -x "$wrapperPath" || fail "wrapper script is not executable: $wrapperPath"
      assertFileContains "$wrapperPath" "API_TOKEN=\$(cat /run/secrets/api_token)"
      assertFileContains "$wrapperPath" "export API_TOKEN"
      assertFileContains "$wrapperPath" "exec my-mcp --flag value"

      ${lib.getExe pkgs.jq} --sort-keys . "$HOME/${settingsPath}" > "$TMPDIR/actual-settings.json"
      ${lib.getExe pkgs.gnused} "s|@WRAPPER@|$wrapperPath|g" ${expectedSettingsTemplate} \
        | ${lib.getExe pkgs.jq} --sort-keys . > "$TMPDIR/expected-settings.json"

      assertFileContent "$TMPDIR/actual-settings.json" "$TMPDIR/expected-settings.json"
    '';
}
