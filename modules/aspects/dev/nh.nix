_: {
  den.aspects.dev.homeManager = {flakePath, ...}: {
    programs.nh = {
      enable = true;
      osFlake = flakePath;
    };
  };
}
