# pi has no per-tool approval of its own: extensions/ adds confirmations
# for publications, heavy Nix operations, secrets and MCP calls.
# ticket-tracker.ts shows which ticket each parallel pi session works on, feeds
# the Kitty tab bar and sends a notification when pi waits for the user.
# quota-footer.ts draws the context and the provider quotas in the footer.
# quota-notice.ts tells the agent when a provider quota changes level and lets it
# read both quotas, so it can pick the provider of its next subagents.
_: {
  den.aspects.yoann.homeManager = {
    config,
    flakePath,
    lib,
    pkgs,
    ...
  }: let
    link = path: config.lib.file.mkOutOfStoreSymlink "${flakePath}/modules/users/yoann/${path}";
    opengrep = pkgs.linkFarm "opengrep" {
      "bin/opengrep" = pkgs.fetchurl {
        url = "https://github.com/opengrep/opengrep/releases/download/v2.2.0/opengrep_linux_x86";
        hash = "sha256-upHN1aXN9QMIXJxr3tpaJGgn4i743NioUyq1EkuPZfo=";
        executable = true;
      };
    };
  in {
    ai.piMcpCommands.forgejo = config.ai.authenticatedMcpServers.forgejo;

    programs.pi-coding-agent = {
      # Home Manager appends these to PATH so project devShells take precedence.
      extraPackages = with pkgs; [
        nodejs

        nixd
        alejandra
        deadnix
        statix

        pyright
        (python3Packages.toPythonApplication python3Packages.jedi-language-server)
        ruff

        bash-language-server
        shellcheck
        shfmt
        yaml-language-server
        yamllint
        hadolint
        taplo

        marksman
        markdownlint-cli2
        typescript
        typescript-language-server
        vscode-langservers-extracted
        biome
        htmlhint
        oxlint
        prettier

        tofu-ls
        tflint

        clang-tools
        gitleaks
        opengrep
      ];
      # Only the declared keys are merged: pi keeps writing the rest of settings.json
      mutableSettings = true;
      settings = {
        # subagents.json sets scopeModels, so this is also the subagent allowlist:
        # keep it in sync with agent-layer/subagent-models.md
        enabledModels = [
          "claude-code/claude-opus-5-6"
          "openai/gpt-6.3-astra"
          "claude-code/claude-sonnet-5-6"
          "openai/gpt-6.2-sol"
          "openai/gpt-6.1-terra"
          "claude-code/claude-haiku-5-5"
          "openai/gpt-6-luna"
        ];
        packages = [
          "npm:pi-web-access@0.49.0"
          "npm:@tintinweb/pi-subagents@0.27.0"
          "npm:pi-lens@4.9.0"
          "npm:pi-background-tasks@2.8.1"
          "npm:pi-context-view@0.11.0"
          "npm:pi-diff-review@0.1.31"
          # Its companion browser extension is loaded unpacked in Helium from the npm
          # install: reload it there after each version bump
          "npm:pi-chrome@0.15.58"
          # Routes Claude models through the claude CLI so they draw on the subscription quota
          "git:github.com/earendil-works/pi-claude-code@53f46bb5f05ac97c01f077b5bc7b6bb765ce415f"
        ];
      };
    };

    home = {
      activation.piSubagentsSettings = lib.hm.dag.entryAfter ["linkGeneration"] (
        lib.hm.generators.mkImpureConfigMerger {
          inherit pkgs;
          format = "json";
          empty = "{}";
          mode = "600";
          path = "${config.programs.pi-coding-agent.configDir}/subagents.json";
          staticSettings = ./subagents.json;
          jqOperation = "$dynamic * $static";
        }
      );

      sessionVariables = {
        PI_LENS_DISABLE_LSP_INSTALL = "1";
        PI_LENS_DISABLE_TOOL_INSTALL = "1";

        # pi-background-tasks: shell jobs only, without delegated agents, Fusion,
        # attestation or its Anthropic attribution rewriting
        PI_BG_FEATURES = "process";
      };

      file = {
        ".pi/agent/AGENTS.md".source = link "agent-layer/AGENTS.md";
        ".pi/agent/extensions".source = link "pi/extensions";
        ".pi/agent/web-search.json".source = link "pi/web-search.json";
        # pi-lens skips the job files pi-background-tasks writes into each project,
        # and drops typos: an English-only spell checker on mostly French prose.
        # tofu-ls replaces terraform-ls, which rejects OpenTofu's encryption blocks.
        # Codemode exposure keeps its tool descriptions out of every model request
        ".pi-lens/config.json".source = link "pi/pi-lens.json";
        # Whole directory: the pi HM module writes nothing into it, unlike ~/.claude/skills
        ".pi/agent/skills".source = link "agent-layer/skills";
      };
    };
  };
}
