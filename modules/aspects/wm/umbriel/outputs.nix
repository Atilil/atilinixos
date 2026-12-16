_: {
  den.aspects.umbriel.homeManager = {
    osConfig,
    lib,
    ...
  }: {
    programs.umbriel.settings.output =
      lib.mapAttrs (_name: o: {
        mode = "${toString o.width}x${toString o.height}@${toString o.refresh}";
        position = [o.x o.y];
        inherit (o) scale;
        focus_at_startup = o.primary;
      })
      osConfig.machine.outputs;
  };
}
