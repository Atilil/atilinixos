_: {
  den.aspects.ai.homeManager = {
    pkgs,
    lib,
    ...
  }: {
    programs.opencode = {
      enable = true;
      package = lib.mkDefault pkgs.llm-agents.opencode;
      enableMcpIntegration = true;
      # OpenCode 2 reads the theme from cli.json, not tui.json: https://opencode.ai/v2/docs/themes
      cli.theme = {
        name = "system";
        mode = "system";
      };
    };
  };
}
