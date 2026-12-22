# pi has no per-tool approval of its own: extensions/ adds confirmations
# for publications, heavy Nix operations, secrets and MCP calls.
# ticket-tracker.ts shows which ticket each parallel pi session works on.
_: {
  den.aspects.yoann.homeManager = {
    config,
    flakePath,
    pkgs,
    ...
  }: let
    link = path: config.lib.file.mkOutOfStoreSymlink "${flakePath}/modules/users/yoann/${path}";
  in {
    ai.piMcpCommands.forgejo = config.ai.authenticatedMcpServers.forgejo;

    programs.pi-coding-agent = {
      # pi installs npm packages itself and needs npm on its PATH;
      # pi-lens finds its language servers there instead of downloading them
      extraPackages = with pkgs; [nodejs nixd pyright marksman];
      # Only the declared keys are merged: pi keeps writing the rest of settings.json
      mutableSettings = true;
      settings.packages = [
        "npm:pi-web-access@0.49.0"
        "npm:@tintinweb/pi-subagents@0.27.0"
        "npm:pi-lens@4.7.0"
        "npm:pi-background-tasks@2.6.10"
        "npm:pi-context-view@0.10.0"
        "npm:pi-diff-review@0.1.31"
        # Routes Claude models through the claude CLI so they draw on the subscription quota
        "git:github.com/earendil-works/pi-claude-code@53f46bb5f05ac97c01f077b5bc7b6bb765ce415f"
      ];
    };

    # pi-background-tasks: shell jobs only, without delegated agents, Fusion,
    # attestation or its Anthropic attribution rewriting
    home.sessionVariables.PI_BG_FEATURES = "process";

    home.file = {
      ".pi/agent/AGENTS.md".source = link "agent-layer/AGENTS.md";
      ".pi/agent/extensions".source = link "pi/extensions";
      ".pi/agent/web-search.json".source = link "pi/web-search.json";
      # pi-lens skips the job files pi-background-tasks writes into each project,
      # and drops typos: an English-only spell checker on mostly French prose
      ".pi-lens/config.json".source = link "pi/pi-lens.json";
      # Whole directory: the pi HM module writes nothing into it, unlike ~/.claude/skills
      ".pi/agent/skills".source = link "agent-layer/skills";
    };
  };
}
