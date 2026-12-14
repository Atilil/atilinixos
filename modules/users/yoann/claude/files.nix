_: {
  den.aspects.yoann.homeManager = {
    config,
    lib,
    flakePath,
    ...
  }: let
    # Out-of-store links: editable live, by hand and by Claude Code itself
    claudeFiles = "${flakePath}/modules/users/yoann/claude";
    layerFiles = "${flakePath}/modules/users/yoann/agent-layer";
    link = path: config.lib.file.mkOutOfStoreSymlink "${claudeFiles}/${path}";
    linkLayer = path: config.lib.file.mkOutOfStoreSymlink "${layerFiles}/${path}";
  in {
    home = {
      # Direct link, not home.file: /config refuses to write when the link goes through /nix/store
      activation.claudeSettings = lib.hm.dag.entryAfter ["linkGeneration"] ''
        run ln -sfn ${claudeFiles}/settings.json $HOME/.claude/settings.json
      '';

      # Whole directories: adding an agent or hook needs no Nix edit
      file = {
        ".claude/CLAUDE.md".source = linkLayer "AGENTS.md";
        # ~/Projets is not a repo, so no versioned CLAUDE.md link can point Claude Code at AGENTS.md
        "Projets/CLAUDE.md".source = linkLayer "workspace/AGENTS.md";
        ".claude/agents".source = link "agents";
        ".claude/hooks".source = link "hooks";
      };
    };
  };
}
