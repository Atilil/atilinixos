{
  lib,
  den,
  inputs,
  ...
}: let
  flakePath = "/home/yoann/Projets/nixos";
  fleet = {
    x86_64-linux = {
      laptop = ["yoann" "audrey"];
      ideapad = ["maria"];
      bigtop = ["yoann"];
    };
  };

  # mkHosts: ["u1" "u2"] -> { users = { u1 = {}; u2 = {}; }; }
  mkHosts = users: {
    users = lib.genAttrs users (_: {});
  };

  # Exposes nixpkgs-unstable as pkgs.unstable.<pkg> (usage: programs.foo.package = pkgs.unstable.foo).
  # Imported rather than legacyPackages so allowUnfree applies.
  unstableOverlay = _: prev: {
    unstable = import inputs.nixpkgs-unstable {
      system = prev.stdenv.hostPlatform.system;
      config = nixpkgsConfig;
    };
  };
  nixpkgsConfig = {
    allowUnfree = true;
  };
in {
  flake.lib = {
    inherit flakePath;
    # Admin public key, authorised on root of remote hosts. flake.lib is single-definition: keep it here.
    adminSshKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHmioSel9+Ui/9dLqOQiQ6kV+LFzkvzjXS0VIQeS0ZeQ";
  };

  den = {
    default = {
      os = _: {
        _module.args.flakePath = flakePath;
        system.stateVersion = "25.11"; # WARNING: set at the initial installation, never change
        nixpkgs.config = nixpkgsConfig;
        nixpkgs.overlays = [unstableOverlay];
      };

      # HM is integrated in NixOS: it inherits nixpkgs config and overlays from os above
      homeManager = _: {
        _module.args.flakePath = flakePath;
        home.stateVersion = "25.11"; # WARNING: set at the initial installation, never change
      };
    };

    schema = {
      user.classes = lib.mkDefault ["homeManager"]; # Home Manager for every user, unless a user's classes say otherwise
      conf.includes = []; # Aspects common to all entities (hosts, users)
      host.includes = with den; [
        # Aspects common to all hosts: add here instead of repeating in each host
        aspects.home-manager
        aspects.plymouth
        # Users' system content (nixos/os, provides.to-hosts) reaches their hosts only on opt-in
        # since https://github.com/denful/den/issues/694
        batteries.user-aspects
        batteries.mutual-provider
      ];

      # Aspects common to all users: add here instead of repeating in each user
      user.includes = with den; [
        batteries.define-user
        aspects.browser
        aspects.user-dirs
        aspects.user-info
      ];
    };

    # See https://den.denful.dev/guides/declare-hosts/
    hosts =
      lib.mapAttrs (
        _: systemHosts:
          lib.mapAttrs (_: mkHosts) systemHosts
      )
      fleet;
  };
}
