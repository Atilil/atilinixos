_: {
  den.aspects.ai.homeManager = {
    config,
    lib,
    pkgs,
    ...
  }: {
    options.ai.piMcpCommands = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = {};
      description = "Additional MCP server commands exposed only to Pi.";
    };

    config.programs.pi-coding-agent = {
      enable = true;
      package = lib.mkDefault pkgs.llm-agents.pi;
    };

    # Home Manager owns mcp.json, so `pi mcp add` cannot update it.
    config.home.file.".pi/agent/mcp.json".source = (pkgs.formats.json {}).generate "pi-mcp.json" {
      mcpServers =
        lib.mapAttrs (_: server: lib.hm.mcp.transformMcpServer {inherit server;}) config.programs.mcp.servers
        // lib.mapAttrs (_: command: {inherit command;}) config.ai.piMcpCommands;
    };
  };
}
