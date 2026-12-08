{den, ...}: {
  # Windows stays the default boot entry (see bigtop-base); the headless `ai` specialisation lives in ai.nix.
  den.aspects.bigtop.includes = with den.aspects; [
    bigtop-base
    bigtop-desktop
  ];
}
