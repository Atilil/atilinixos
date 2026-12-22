_: {
  den.aspects.yoann.homeManager = {
    config,
    lib,
    pkgs,
    ...
  }: let
    # Read-only token for gh inside Claude Code
    claudeWithGhToken = pkgs.symlinkJoin {
      name = "claude-code-gh-token";
      paths = [pkgs.llm-agents.claude-code];
      nativeBuildInputs = [pkgs.makeWrapper];
      postBuild = ''
        wrapProgram $out/bin/claude \
          --run 'if [ -r /run/secrets/github_classic_token_yoann ]; then export GH_TOKEN="$(cat /run/secrets/github_classic_token_yoann)"; else export GH_TOKEN=secret-missing; fi'
      '';
      inherit (pkgs.llm-agents.claude-code) version meta;
    };
  in {
    programs.claude-code = {
      package = claudeWithGhToken;
      mcpServers = lib.mapAttrs (_: command: {inherit command;}) config.ai.authenticatedMcpServers;
    };
  };
}
