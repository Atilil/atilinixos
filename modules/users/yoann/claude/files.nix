_: {
  den.aspects.yoann.homeManager = {
    config,
    lib,
    flakePath,
    ...
  }: let
    # Out-of-store links: editable live, by hand and by Claude Code itself
    claudeFiles = "${flakePath}/modules/users/yoann/claude";
    link = path: config.lib.file.mkOutOfStoreSymlink "${claudeFiles}/${path}";
  in {
    # Direct link, not home.file: /config refuses to write when the link goes through /nix/store
    home.activation.claudeSettings = lib.hm.dag.entryAfter ["linkGeneration"] ''
      run ln -sfn ${claudeFiles}/settings.json $HOME/.claude/settings.json
    '';

    # Whole directories: adding a skill, agent or hook needs no Nix edit
    home.file = {
      ".claude/CLAUDE.md".source = link "CLAUDE.md";
      "Projets/CLAUDE.md".source = link "workspace/CLAUDE.md";
      ".claude/skills".source = link "skills";
      ".claude/agents".source = link "agents";
      ".claude/hooks".source = link "hooks";
    };
  };
}
