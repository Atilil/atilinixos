{inputs, ...}: {
  den.aspects.ideapad.os = {
    config,
    pkgs,
    lib,
    ...
  }: let
    breeze = pkgs.kdePackages.breeze;
    # Follows maria's Plasma scheme (set in plasma-rice; home-manager runs as a NixOS module).
    dark = config.home-manager.users.maria.programs.plasma.workspace.colorScheme == "BreezeDark";
    common = {
      primary = "#3daee9";
      on_primary = "#ffffff";
      tertiary = "#27ae60";
      on_tertiary = "#ffffff";
      error = "#da4453";
      on_error = "#ffffff";
      shadow = "#000000";
      hover = "#3daee9";
      on_hover = "#ffffff";
    };
    palette =
      common
      // (
        if dark
        then {
          secondary = "#1d99f3";
          on_secondary = "#ffffff";
          surface = "#202326";
          on_surface = "#fcfcfc";
          surface_variant = "#292c30";
          on_surface_variant = "#a1a9b1";
          outline = "#4d4d4d";
        }
        else {
          secondary = "#2980b9";
          on_secondary = "#ffffff";
          surface = "#eff0f1";
          on_surface = "#232629";
          surface_variant = "#e3e5e7";
          on_surface_variant = "#707d8a";
          outline = "#bdc3c7";
        }
      );
  in {
    # Unlock KWallet at login (plasma6 only wires `login`); needs identical passwords.
    security.pam.services.greetd.kwallet.enable = true;

    services.displayManager.noctalia-greeter = {
      # hide-single-session.patch hides the session selector, which upstream cannot do by option.
      # Replaces the feature's package, so the layout patch is repeated here.
      package = lib.mkForce (inputs.noctalia-greeter.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs (old: {
        patches =
          (old.patches or [])
          ++ [
            ../../aspects/wm/greeter/layout-user-session.patch
            ./hide-single-session.patch
          ];
      }));

      settings = {
        # Name as listed by `noctalia-greeter sessions`.
        session.default = "Plasma (Wayland)";
        user.default = "maria";

        appearance = {
          scheme = "Synced"; # use the palette below
          theme_mode =
            if dark
            then "dark"
            else "light";
          hide_logo = true;
          scheme_selector_position = "hidden";
          font_family = "Noto Sans";
          inherit palette;
          wallpaper = {
            path = "${breeze}/share/wallpapers/Next/contents/${
              if dark
              then "images_dark"
              else "images"
            }/5120x2880.png";
            fill_mode = "crop";
          };
        };

        cursor = {
          theme = "breeze_cursors";
          size = 24;
          path = "${breeze}/share/icons";
        };
      };
    };
  };
}
