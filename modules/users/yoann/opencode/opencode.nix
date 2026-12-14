_: {
  den.aspects.yoann.homeManager = {
    config,
    pkgs,
    flakePath,
    ...
  }: {
    programs.opencode = {
      enable = true;
      package = pkgs.unstable.opencode;
      enableMcpIntegration = true;
      # OpenCode 2 reads the theme from cli.json, not tui.json: https://opencode.ai/v2/docs/themes
      cli.theme = {
        name = "system";
        mode = "system";
      };
    };

    # Out of store, editable without a rebuild. Personal skills need no link:
    # opencode also reads ~/.claude/skills (https://opencode.ai/v2/docs/skills).
    xdg.configFile."opencode/AGENTS.md".source =
      config.lib.file.mkOutOfStoreSymlink "${flakePath}/modules/users/yoann/agent-layer/AGENTS.md";
  };
}
