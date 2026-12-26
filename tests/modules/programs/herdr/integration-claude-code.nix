{ config, ... }:

{
  programs.herdr = {
    enable = true;
    package = config.lib.test.mkStubPackage {
      name = "herdr";
      buildScript = ''
        install -Dm755 /dev/null $out/bin/herdr
        mkdir -p $out/share/herdr/integrations/claude
        echo "# HERDR_INTEGRATION_ID=claude" \
          > $out/share/herdr/integrations/claude/herdr-agent-state.sh
      '';
    };
    integrations.claude-code.enable = true;
  };

  programs.claude-code = {
    enable = true;
    # Hooks declared by the user must be kept.
    settings.hooks.SessionStart = [
      {
        matcher = "startup";
        hooks = [
          {
            type = "command";
            command = "echo user-hook";
          }
        ];
      }
    ];
  };

  nmt.script = ''
    assertFileContains \
      home-files/.claude/hooks/herdr-agent-state.sh \
      "HERDR_INTEGRATION_ID=claude"

    assertFileContent \
      home-files/.claude/settings.json \
      ${./integration-claude-code-settings.json}
  '';
}
