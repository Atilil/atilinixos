{inputs, ...}: let
  patchedGreeter = pkgs: patches:
    inputs.noctalia-greeter.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs (old: {
      patches = (old.patches or []) ++ patches;
    });
in {
  # Noctalia greeter (greetd). `follows` keeps glibc/libglvnd identical to the
  # host so the greeter loads the system mesa drivers without ABI mismatch; the
  # package is small, so the lost upstream binary cache costs one local build.
  flake-file.inputs.noctalia-greeter = {
    # renovate: datasource=github-tags depName=noctalia-dev/noctalia-greeter
    url = "github:noctalia-dev/noctalia-greeter/v1.7.2";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  den.aspects.greeter = {
    os = {
      config,
      pkgs,
      lib,
      ...
    }: let
      xkb = config.services.xserver.xkb;
    in {
      # The greeter user needs the Nordzy cursor installed system-wide when a host selects it.
      # Kept here, not in the hosts, to preserve systemPackages merge order.
      environment.systemPackages = lib.optional ((config.services.displayManager.noctalia-greeter.settings.cursor.theme or "") == "Nordzy-cursors") pkgs.nordzy-cursor-theme;

      # The flake module only: nixpkgs 26.05 ships no noctalia-greeter module.
      imports = [inputs.noctalia-greeter.nixosModules.default];

      services.displayManager.noctalia-greeter = {
        enable = true;

        # Adds a keyboard layout indicator and per-user sessions ([session.users]).
        package = patchedGreeter pkgs [./greeter/layout-user-session.patch];

        # Lets yoann push the Noctalia wallpaper/palette/font to the greeter (sync.toml)
        # through polkit without a password prompt. Defaults for the yoann-centric hosts;
        # a host with another login model overrides them.
        passwordless-sync-users = lib.mkDefault ["yoann"];

        settings = {
          session.default = lib.mkDefault "Hyprland (uwsm-managed)";
          user.default = lib.mkDefault "yoann";

          # Reuse the system XKB layout from the clavier aspect.
          keyboard = {
            inherit (xkb) layout variant options;
            numlock = true;
          };
          appearance = {
            hide_logo = true;
          };
          clock = {
            enabled = true;
          };
        };
      };

      # Unlock KWallet at login (plasma6 only wires `login`); needs identical passwords.
      security.pam.services.greetd.kwallet.enable = true;
    };
  };
}
