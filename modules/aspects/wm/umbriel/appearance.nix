_: {
  den.aspects.umbriel.homeManager.programs.umbriel.settings = {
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
}
