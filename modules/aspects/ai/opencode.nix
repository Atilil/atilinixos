_: {
  den.aspects.ai.homeManager = _: {
    programs.opencode = {
      enable = true;
      enableMcpIntegration = true;
      web.enable = true;
      cli.theme = {
        name = "system";
        mode = "system";
      };
    };
  };
}
