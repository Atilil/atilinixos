{inputs, ...}: {
  # No nixpkgs follows: the packages must match numtide's builds to hit their binary cache.
  # No tags upstream; Renovate's lock file maintenance bumps it.
  flake-file.inputs.llm-agents.url = "github:numtide/llm-agents.nix";

  # Exposes numtide/llm-agents.nix as pkgs.llm-agents.<pkg> (usage: programs.foo.package = pkgs.llm-agents.foo).
  den.default.os = {
    nixpkgs.overlays = [
      (_: prev: {
        llm-agents = inputs.llm-agents.packages.${prev.stdenv.hostPlatform.system};
      })
    ];
  };
}
