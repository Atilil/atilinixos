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
      ".pi/agent/AGENTS.md".source = linkLayer "AGENTS.md";
      ".pi/agent/extensions/gh-guard.ts".source =
        config.lib.file.mkOutOfStoreSymlink "${flakePath}/modules/users/yoann/pi/gh-guard.ts";
      ".pi/agent/extensions/secret-guard.ts".source =
        config.lib.file.mkOutOfStoreSymlink "${flakePath}/modules/users/yoann/pi/secret-guard.ts";
      ".pi/agent/extensions/nix-guard.ts".source =
        config.lib.file.mkOutOfStoreSymlink "${flakePath}/modules/users/yoann/pi/nix-guard.ts";
      # Whole directory: the pi HM module writes nothing into it, unlike ~/.claude/skills
      ".pi/agent/skills".source = linkLayer "skills";
      # Store file, so `pi mcp add` fails: every server is declared in programs.mcp
      ".pi/agent/mcp.json".source = (pkgs.formats.json {}).generate "pi-mcp.json" {
        mcpServers = lib.mapAttrs (_: server: lib.hm.mcp.transformMcpServer {inherit server;}) servers;
      };
    };
  };
}
