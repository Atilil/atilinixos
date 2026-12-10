_: {
  den.aspects.home-manager = {
    os = {pkgs, ...}: {
      home-manager = {
        useGlobalPkgs = true;
        useUserPackages = true;
        backupCommand = "${pkgs.trashy}/bin/trash";
      };
    };
  };
}
