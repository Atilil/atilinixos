_: {
  den.aspects.laptop.os = {
    pkgs,
    lib,
    config,
    ...
  }: let
    cfg = config.services.displayManager.noctalia-greeter;
    # Stable, colon-free alias for the Intel iGPU (see the udev rule below).
    igpu = "/dev/dri/igpu-card";
  in {
    services.displayManager.noctalia-greeter = {
      # Let yoann push the Noctalia wallpaper/palette/font to the greeter
      # (sync.toml) through polkit without a password prompt.
      passwordless-sync-users = ["yoann"];

      settings = {
        session = {
          default = "Hyprland (uwsm-managed)";
          users = {
            yoann = "Hyprland (uwsm-managed)";
            audrey = "Plasma (Wayland)";
          };
        };

        user.default = "yoann";

        output = {
          name = "DP-1";
          width = 3840;
          height = 1600;
        };

        cursor = {
          theme = "Nordzy-cursors";
          size = 32;
          path = "${pkgs.nordzy-cursor-theme}/share/icons";
        };
      };
    };

    # Restrict the greeter compositor to the Intel iGPU: the late-appearing DisplayLink evdi device
    # causes the dlm boot race and the multi-GPU black screen (issue #59).
    # Mirrors the module's default command, adding only the env assignment.
    services = {
      greetd.settings.default_session.command = "${lib.getExe' pkgs.coreutils "env"} WLR_DRM_DEVICES=${igpu} XDG_DATA_DIRS=${config.services.displayManager.sessionData.desktops}/share ${cfg.package}/bin/noctalia-greeter-session -- ${cfg.greeter-args}";
      # wlroots splits WLR_DRM_DEVICES on ':' without escaping, so the by-path links (pci-0000:00:02.0)
      # cannot be used: alias keyed on the i915 driver instead of the volatile cardN.
      # mkBefore keeps this rule ahead of the other udev rules.
      udev.extraRules = lib.mkBefore ''
        SUBSYSTEM=="drm", KERNEL=="card[0-9]*", SUBSYSTEMS=="pci", DRIVERS=="i915", SYMLINK+="dri/igpu-card"
      '';
    };

    security.pam.services.greetd = {
      fprintAuth = false;
      kwallet.enable = true;
    };
  };
}
