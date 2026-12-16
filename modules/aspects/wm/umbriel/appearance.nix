_: {
  den.aspects.umbriel.homeManager = {
    programs.umbriel.settings = {
      # Colors come from Noctalia's generated noctalia.toml. Optional: a missing
      # file (fresh install, template off) must not break the config. Noctalia's
      # post-hook adds this exact entry, so finding it leaves config.toml unwritten.
      include.optional.files = ["noctalia.toml"];

      appearance.blur = {
        # Rayon du flou (plus petit que le défaut interne)
        radius = 3;
      };

      # Coin supérieur gauche : ouvre la vue d'ensemble après 500 ms
      hot_corners.top_left = {
        enabled = true;
        delay_ms = 500;
        action = "overview-open";
      };
    };

    programs.noctalia.settings.theme.templates.builtin_ids = ["umbriel"];
  };
}
