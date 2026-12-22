{inputs, ...}: {
  flake-file.inputs.hex = {
    # The module defaults to this flake's package, so binary and module
    # settings stay on the same release when Renovate bumps the tag.
    # renovate: datasource=github-tags depName=anomalyco/hex
    url = "github:anomalyco/hex/v3.9.1";
    inputs.nixpkgs.follows = "nixpkgs";
    inputs.home-manager.follows = "home-manager";
  };

  den.aspects.hex.homeManager = {
    imports = [inputs.hex.homeManagerModules.hex];

    programs.hex.enable = true;
  };
}
