_: {
  den.aspects.yoann.homeManager = {
    config,
    lib,
    flakePath,
    ...
  }: let
    layerFiles = "${flakePath}/modules/users/yoann/agent-layer";
    linkLayer = path: config.lib.file.mkOutOfStoreSymlink "${layerFiles}/${path}";
    skills = lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./agent-layer/skills);
  in {
    # HM links new files before removing old ones. A directory symlink would
    # redirect writes into the repository during migration.
    home.activation.claudeSkillsRealDir = lib.hm.dag.entryBefore ["linkGeneration"] ''
      if [ -L $HOME/.claude/skills ]; then run rm $HOME/.claude/skills; fi
    '';

    home.file =
      {
        "Projets/AGENTS.md".source = linkLayer "workspace/AGENTS.md";
      }
      # OpenCode reads this path even without Claude Code. HM needs a real
      # directory for its plugin, so link each personal skill separately.
      // lib.mapAttrs' (name: _: lib.nameValuePair ".claude/skills/${name}" {source = linkLayer "skills/${name}";}) skills;
  };
}
