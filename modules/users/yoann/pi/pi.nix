# Test harness: use it only in throwaway repos, with no secrets loaded (no `use openbao`).
# pi has no per-tool approval, so it never gets the authenticated MCP servers.
_: {
  den.aspects.yoann.homeManager = {
    config,
    lib,
    pkgs,
    flakePath,
    ...
  }: let
    layerFiles = "${flakePath}/modules/users/yoann/agent-layer";
    linkLayer = path: config.lib.file.mkOutOfStoreSymlink "${layerFiles}/${path}";

    # Guard against a credentialed server ever landing in the shared group
    servers = removeAttrs config.programs.mcp.servers ["forgejo" "github"];
  in {
    programs.pi-coding-agent = {
      enable = true;
      package = pkgs.unstable.pi-coding-agent;
    };

    home.file = {
      ".pi/agent/AGENTS.md".source = linkLayer "CLAUDE.md";
      # Whole directory: the pi HM module writes nothing into it, unlike ~/.claude/skills
      ".pi/agent/skills".source = linkLayer "skills";
      # Store file, so `pi mcp add` fails: every server is declared in programs.mcp
      ".pi/agent/mcp.json".source = (pkgs.formats.json {}).generate "pi-mcp.json" {
        mcpServers = lib.mapAttrs (_: server: lib.hm.mcp.transformMcpServer {inherit server;}) servers;
      };
    };
  };
}
