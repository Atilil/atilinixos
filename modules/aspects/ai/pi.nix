_: {
  den.aspects.ai.homeManager = {
    config,
    lib,
    pkgs,
    ...
  }: {
    programs.pi-coding-agent = {
      enable = true;
      package = lib.mkDefault pkgs.unstable.pi-coding-agent;
    };

    # The pi HM module has no MCP integration. A store file also makes `pi mcp add`
    # fail, so every server is declared in programs.mcp.
    home.file.".pi/agent/mcp.json".source = (pkgs.formats.json {}).generate "pi-mcp.json" {
      mcpServers = lib.mapAttrs (_: server: lib.hm.mcp.transformMcpServer {inherit server;}) config.programs.mcp.servers;
    };
  };
}
