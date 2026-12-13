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
          ".claude/CLAUDE.md".source = link "CLAUDE.md";
          "Projets/CLAUDE.md".source = link "workspace/CLAUDE.md";
          ".claude/agents".source = link "agents";
          ".claude/hooks".source = link "hooks";
        }
        # One link per skill: HM writes its own plugin into ~/.claude/skills,
        # so that directory must stay real. A new skill needs a rebuild.
        // lib.mapAttrs' (name: _: lib.nameValuePair ".claude/skills/${name}" {source = link "skills/${name}";})
        (lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./skills));
    };
  };
}
