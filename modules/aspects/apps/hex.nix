{inputs, ...}: {
  flake-file.inputs.hex = {
    # Keep in step with pkgs.anomaly-hex so module settings match the binary.
    # renovate: datasource=github-tags depName=anomalyco/hex
    url = "github:anomalyco/hex/v3.9.0";
    inputs.nixpkgs.follows = "nixpkgs";
    inputs.home-manager.follows = "home-manager";
  };

  den.aspects.hex.homeManager = {pkgs, ...}: {
    imports = [inputs.hex.homeManagerModules.hex];

    programs.hex = {
      enable = true;
      package = pkgs.anomaly-hex;
    };
  };
}
