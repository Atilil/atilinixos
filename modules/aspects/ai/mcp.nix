_: {
  den.aspects.ai.homeManager = {
    lib,
    pkgs,
    ...
  }: let
    githubMcpWrapper = pkgs.writeShellScript "github-mcp-wrapper" ''
      export GITHUB_PERSONAL_ACCESS_TOKEN="$(cat /run/secrets/github_token_yoann)"
      exec ${pkgs.github-mcp-server}/bin/github-mcp-server stdio
    '';
    # Token read from OpenBao at startup with the session opened by `use openbao` (direnv):
    # it reaches the server's environment only, never the shell.
    forgejoMcpWrapper = pkgs.writeShellScript "forgejo-mcp-wrapper" ''
      if [ -z "''${BAO_ADDR:-}" ]; then
        echo "forgejo-mcp: BAO_ADDR unset, start the agent in a repo whose .envrc calls 'use openbao'" >&2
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
    # Kept out of programs.mcp, which every harness receives: only adapters with per-tool
    # approval (Claude Code, opencode) inject this group.
    options.ai.authenticatedMcpServers = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      readOnly = true;
      description = "Command of each MCP server that acts with one of yoann's tokens.";
    };

    config = {
      ai.authenticatedMcpServers = {
        github = "${githubMcpWrapper}";
        forgejo = "${forgejoMcpWrapper}";
      };

      programs.mcp = {
        enable = true;
        servers = {
          nixos.command = "${pkgs.mcp-nixos}/bin/mcp-nixos";
          terraform.command = "${pkgs.terraform-mcp-server}/bin/terraform-mcp-server";
          sequential-thinking.command = "${pkgs.mcp-server-sequential-thinking}/bin/mcp-server-sequential-thinking";
        };
      };
    };
  };
}
