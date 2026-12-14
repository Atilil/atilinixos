# Test harness: use it only in throwaway repos, with no secrets loaded (no `use openbao`).
# pi has no per-tool approval, so it never gets the authenticated MCP servers.
_: {
  den.aspects.yoann.homeManager = {
    config,
    flakePath,
    ...
  }: let
    link = path: config.lib.file.mkOutOfStoreSymlink "${flakePath}/modules/users/yoann/${path}";
  in {
    home.file = {
      ".pi/agent/AGENTS.md".source = link "agent-layer/AGENTS.md";
      ".pi/agent/extensions/gh-guard.ts".source = link "pi/gh-guard.ts";
      ".pi/agent/extensions/secret-guard.ts".source = link "pi/secret-guard.ts";
      ".pi/agent/extensions/nix-guard.ts".source = link "pi/nix-guard.ts";
      # Whole directory: the pi HM module writes nothing into it, unlike ~/.claude/skills
      ".pi/agent/skills".source = link "agent-layer/skills";
    };
  };
}
