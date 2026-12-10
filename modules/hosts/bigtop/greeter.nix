_: {
  den.aspects.bigtop.os = {pkgs, ...}: {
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
