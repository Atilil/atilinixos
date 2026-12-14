_: {
  den.aspects.yoann.homeManager = {
    config,
    lib,
    pkgs,
    flakePath,
    ...
  }: let
    link = path: config.lib.file.mkOutOfStoreSymlink "${flakePath}/modules/users/yoann/${path}";
  in {
    programs.opencode = {
      enable = true;
      package = pkgs.unstable.opencode;
      enableMcpIntegration = true;
      settings = {
        mcp =
          lib.mapAttrs (_: command: {
            type = "local";
            command = [command];
          })
          config.ai.authenticatedMcpServers;
        # Writes go through yoann's tokens, so they need approval; reads do not.
        # Last match wins: https://opencode.ai/v2/docs/permissions
        permissions =
          map (action: {
            inherit action;
            resource = "*";
            effect = "ask";
          }) ["forgejo_*" "github_*"]
          ++ map (action: {
            inherit action;
            resource = "*";
            effect = "allow";
          }) ["*_get_*" "*_list_*" "*_search_*" "*_read*"];
      };
      # OpenCode 2 reads the theme from cli.json, not tui.json: https://opencode.ai/v2/docs/themes
      cli.theme = {
        name = "system";
        mode = "system";
      };
    };

    # Out of store, editable without a rebuild. Personal skills need no link:
    # opencode also reads ~/.claude/skills (https://opencode.ai/v2/docs/skills).
    xdg.configFile = {
      "opencode/AGENTS.md".source = link "agent-layer/AGENTS.md";
      "opencode/agents".source = link "opencode/agents";
      "opencode/plugins".source = link "opencode/plugins";
    };
  };
}
