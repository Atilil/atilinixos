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
      activation = {
        # Direct link, not home.file: /config refuses to write when the link goes through /nix/store
        claudeSettings = lib.hm.dag.entryAfter ["linkGeneration"] ''
          run ln -sfn ${claudeFiles}/settings.json $HOME/.claude/settings.json
        '';

        # ~/.claude/skills used to be a link to the repo: HM links new files before removing old
        # ones, so it would write through that link into the repo.
        claudeSkillsRealDir = lib.hm.dag.entryBefore ["linkGeneration"] ''
          if [ -L $HOME/.claude/skills ]; then run rm $HOME/.claude/skills; fi
        '';
      };

      # Whole directories: adding an agent or hook needs no Nix edit
      file =
        {
          ".claude/CLAUDE.md".source = linkLayer "AGENTS.md";
          # ~/Projets is not a repo, so no versioned CLAUDE.md link can point Claude Code at AGENTS.md
          "Projets/AGENTS.md".source = linkLayer "workspace/AGENTS.md";
          "Projets/CLAUDE.md".source = linkLayer "workspace/AGENTS.md";
          ".claude/agents".source = link "agents";
          ".claude/hooks".source = link "hooks";
        }
        # One link per skill: HM writes its own plugin into ~/.claude/skills,
        # so that directory must stay real. A new skill needs a rebuild.
        // lib.mapAttrs' (name: _: lib.nameValuePair ".claude/skills/${name}" {source = linkLayer "skills/${name}";})
        (lib.filterAttrs (_: type: type == "directory") (builtins.readDir ../agent-layer/skills));
    };
  };
}
