_: {
  den.aspects.bigtop.os = {pkgs, ...}: {
    # The greeter user needs the cursor theme installed system-wide.
    environment.systemPackages = [pkgs.nordzy-cursor-theme];

    services.displayManager.noctalia-greeter = {
      settings = {
        session = {
          users = {
            yoann = "Hyprland (uwsm-managed)";
          };
        };
        cursor = {
          theme = "Nordzy-cursors";
          size = 32;
          path = "${pkgs.nordzy-cursor-theme}/share/icons";
        };
      };
    };
  };
}
