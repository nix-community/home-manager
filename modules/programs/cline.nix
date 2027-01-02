{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) literalExpression mkOption;

  upstreamConfigDir = "${config.home.homeDirectory}/.cline";

  jsonFormat = pkgs.formats.json { };

  cfg = config.programs.cline;

  settingsDir = "${cfg.configDir}/data/settings";

  toClineMcpServer =
    server:
    let
      enabled = server.enabled or null;
    in
    removeAttrs server [ "enabled" ]
    # Cline has no `enabled` field, only `disabled`
    // lib.optionalAttrs (enabled != null) { disabled = !enabled; }
    # Cline's transport types are `stdio` and `streamableHttp`
    // lib.optionalAttrs ((server.type or null) == "http") { type = "streamableHttp"; };

  transformMcpServer =
    name: server:
    toClineMcpServer (
      lib.hm.mcp.transformMcpServer {
        inherit server;
        extraTransforms = [
          lib.hm.mcp.addType
          # Cline doesn't support reading environment variables from files
          (lib.hm.mcp.wrapEnvFilesCommand { inherit pkgs name; })
        ];
      }
    );

  sharedMcpServers = lib.optionalAttrs (
    cfg.enableMcpIntegration && config.programs.mcp.enable
  ) config.programs.mcp.servers;

  mergedMcpServers = (lib.mapAttrs transformMcpServer sharedMcpServers) // cfg.mcpServers;

  mutableFiles =
    lib.optionalAttrs (cfg.settings != { }) {
      "${settingsDir}/global-settings.json" = {
        staticSettings = jsonFormat.generate "cline-global-settings.json" cfg.settings;
        jqOperation = "$dynamic * $static";
      };
    }
    // lib.optionalAttrs (mergedMcpServers != { }) {
      "${settingsDir}/cline_mcp_settings.json" = {
        staticSettings = jsonFormat.generate "cline-mcp-settings.json" {
          mcpServers = mergedMcpServers;
        };
        jqOperation = "$dynamic * $static";
      };
    }
    // lib.optionalAttrs (cfg.providers != { }) {
      "${settingsDir}/providers.json" = {
        staticSettings = jsonFormat.generate "cline-providers.json" cfg.providers;
        jqOperation = "$dynamic * $static";
      };
    }
    // lib.optionalAttrs (cfg.models != { }) {
      "${settingsDir}/models.json" = {
        staticSettings = jsonFormat.generate "cline-models.json" cfg.models;
        jqOperation = "$dynamic * $static";
      };
    };
in
{
  meta.maintainers = [ lib.maintainers.folliehiyuki ];

  options.programs.cline = {
    enable = lib.mkEnableOption "Cline coding agent CLI";

    package = lib.mkPackageOption pkgs "cline" { nullable = true; };

    configDir = mkOption {
      type = lib.types.str;
      default = upstreamConfigDir;
      defaultText = literalExpression ''"''${config.home.homeDirectory}/.cline"'';
      example = literalExpression ''"''${config.xdg.configHome}/cline"'';
      description = ''
        Directory holding Cline's configuration and data files.

        Defaults to {file}`~/.cline`, matching the upstream
        {command}`cline` CLI default. The {env}`CLINE_DIR` environment
        variable is exported automatically whenever the directory
        differs from this default.
      '';
    };

    mutableSettings = mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Make the managed configuration files writable. Declared values take
        precedence on activation. Removing a declaration does not remove it from
        the existing file. Stop the application before activation to avoid
        concurrent writes. Comments and formatting are not preserved.

        The managed files are {file}`global-settings.json`,
        {file}`providers.json`, {file}`models.json`, and
        {file}`cline_mcp_settings.json`. Switching back to immutable
        configuration replaces byte-identical files with managed links.
      '';
    };

    enableMcpIntegration = mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to integrate MCP servers config from
        {option}`programs.mcp.servers` into {option}`programs.cline.mcpServers`.

        Note: Settings defined in {option}`programs.mcp.servers` are merged
        with {option}`programs.cline.mcpServers`, with Cline settings taking
        precedence.
      '';
    };

    settings = mkOption {
      inherit (jsonFormat) type;
      default = { };
      example = {
        autoUpdateEnabled = false;
        compactionEnabled = true;
        telemetryOptOut = true;
        tools.web_search.enabled = true;
      };
      description = ''
        JSON configuration written to
        {file}`~/.cline/data/settings/global-settings.json`.
      '';
    };

    providers = mkOption {
      inherit (jsonFormat) type;
      default = { };
      example = {
        version = 1;
        modes = { };
        providers.claude-code = {
          settings.provider = "claude-code";
          tokenSource = "manual";
          updatedAt = "2026-01-01T00:00:00.000Z";
        };
      };
      description = ''
        JSON configuration written to
        {file}`~/.cline/data/settings/providers.json`.

        Cline saves the selected provider to this file whenever a CLI session
        starts, so enable [](#opt-programs.cline.mutableSettings) when you
        declare providers. These values are written to the world-readable Nix
        store, so do not put API keys here; set them through Cline instead.
      '';
    };

    models = mkOption {
      inherit (jsonFormat) type;
      default = { };
      example = {
        version = 1;
        providers.anthropic = {
          models = {
            claude-haiku-4-5 = {
              id = "claude-haiku-4-5";
              name = "Claude Haiku 4.5";
            };
            claude-opus-5-5 = {
              id = "claude-opus-5-5";
              name = "Claude Opus 5.5";
            };
          };
        };
      };
      description = ''
        Discovered models configuration for defined providers written to
        {file}`~/.cline/data/settings/models.json`.
      '';
    };

    mcpServers = mkOption {
      inherit (jsonFormat) type;
      default = { };
      example = {
        local-server = {
          command = "node";
          args = [ "/path/to/server.js" ];
          disabled = false;
        };
      };
      description = ''
        MCP (Model Context Protocol) servers configuration written to
        {file}`~/.cline/data/settings/cline_mcp_settings.json` under the
        `mpcServers` key verbatim.

        These values are written to the world-readable Nix store, so avoid
        putting secrets in `env`, `headers`, `args`, or `url`.

        For a local `command` server that takes a secret through an
        environment variable, you can use {option}`programs.mcp.servers` with
        `env.<NAME>.file = "/run/secrets/..."` and enable both
        {option}`programs.mcp.enable` and
        {option}`programs.cline.enableMcpIntegration`. Home Manager then
        wraps the command so it reads the file at startup. This covers
        environment variables of local servers, not credentials in
        arguments, URLs, or headers.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    home.activation.clineSettings = lib.mkIf (cfg.mutableSettings && mutableFiles != { }) (
      lib.hm.dag.entryAfter [ "linkGeneration" ] (
        lib.concatStringsSep "\n" (
          lib.mapAttrsToList (
            path: file:
            lib.hm.generators.mkImpureConfigMerger {
              inherit pkgs path;
              inherit (file) staticSettings jqOperation;
              format = "json";
              empty = "{}";
              mode = "600";
            }
          ) mutableFiles
        )
      )
    );

    home.activation.clineImmutableSettings = lib.mkIf (!cfg.mutableSettings && mutableFiles != { }) (
      lib.hm.dag.entryBetween [ "linkGeneration" ] [ "writeBoundary" ] (
        lib.concatMapStringsSep "\n" (
          path: lib.hm.generators.mkImpureConfigCleanup { file = config.home.file.${path}; }
        ) (lib.attrNames mutableFiles)
      )
    );

    home = {
      packages = lib.mkIf (cfg.package != null) [ cfg.package ];

      sessionVariables = lib.mkIf (cfg.configDir != upstreamConfigDir) {
        CLINE_DIR = cfg.configDir;

        # The variable fallbacks to ~/.cline/apps/kanban without checking CLINE_DIR
        CLINE_KANBAN_DATA_DIR = "${cfg.configDir}/apps/kanban";
      };

      file = lib.mkIf (!cfg.mutableSettings) (
        lib.mapAttrs (_: file: { source = file.staticSettings; }) mutableFiles
      );
    };
  };
}
