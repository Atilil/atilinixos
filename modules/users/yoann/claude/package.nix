_: {
  den.aspects.yoann.homeManager = {pkgs, ...}: let
    # Read-only token for gh inside Claude Code
    claudeWithGhToken = pkgs.symlinkJoin {
      name = "claude-code-gh-token";
      paths = [pkgs.unstable.claude-code];
      nativeBuildInputs = [pkgs.makeWrapper];
      postBuild = ''
        wrapProgram $out/bin/claude \
          --run 'if [ -r /run/secrets/github_classic_token_yoann ]; then export GH_TOKEN="$(cat /run/secrets/github_classic_token_yoann)"; else export GH_TOKEN=secret-missing; fi'
      '';
      inherit (pkgs.unstable.claude-code) version meta;
    };
    githubMcpWrapper = pkgs.writeShellScript "github-mcp-wrapper" ''
      export GITHUB_PERSONAL_ACCESS_TOKEN="$(cat /run/secrets/github_token_yoann)"
      exec ${pkgs.github-mcp-server}/bin/github-mcp-server stdio
    '';
    # Token read from OpenBao at startup with the session opened by `use openbao` (direnv):
    # it reaches the server's environment only, never the shell.
    forgejoMcpWrapper = pkgs.writeShellScript "forgejo-mcp-wrapper" ''
      if [ -z "''${BAO_ADDR:-}" ]; then
        echo "forgejo-mcp: BAO_ADDR unset, start Claude in a repo whose .envrc calls 'use openbao'" >&2
        exit 1
      fi
      if ! token="$(BAO_CLIENT_TIMEOUT=10 ${pkgs.openbao}/bin/bao kv get -mount=secret -field=token claude/forgejo)"; then
        echo "forgejo-mcp: cannot read secret/claude/forgejo from OpenBao (session expired? run 'direnv reload')" >&2
        exit 1
      fi
      FORGEJO_URL=https://forge.macopla.com FORGEJO_ACCESS_TOKEN="$token" \
        exec ${pkgs.unstable.forgejo-mcp}/bin/forgejo-mcp --transport stdio
    '';
  in {
    programs.claude-code = {
      package = claudeWithGhToken;
      mcpServers = {
        github.command = "${githubMcpWrapper}";
        forgejo.command = "${forgejoMcpWrapper}";
      };
    };
  };
}
