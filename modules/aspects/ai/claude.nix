_: {
  den.aspects.ai.homeManager = {
    pkgs,
    lib,
    ...
  }: {
    home.packages = [
      pkgs.python3
      pkgs.unstable.sox
    ];

    programs.claude-code = {
      enable = true;
      package = lib.mkDefault pkgs.unstable.claude-code;
      enableMcpIntegration = true;
    };
  };
}
