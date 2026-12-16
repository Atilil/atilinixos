_: {
  den.aspects.umbriel.homeManager.programs.umbriel.settings = {
    # Règles de fenêtres : appliquées dans l'ordre, la dernière gagne
    window_rule = [
      {
        # Flou derrière toutes les fenêtres
        blur = true;
      }
      {
        # Réglages Noctalia en fenêtre flottante 1020x900
        match.app_id = "^dev.noctalia.Noctalia$";
        default_floating = true;
        default_floating_size_px = {
          width = 1020;
          height = 900;
        };
      }
      {
        # Sélecteur de partage d'écran en flottant 800x600
        match.app_id = "^dev.noctalia.UmbrielSharePicker$";
        default_floating = true;
        default_floating_size_px = {
          width = 800;
          height = 600;
        };
      }
      {
        # Fenêtres lancées avec la classe center-float : flottantes, centrées, à 80 % de la largeur et de la hauteur
        match.app_id = "^center-float$";
        default_floating = true;
        default_floating_size = {
          width = 0.8;
          height = 0.8;
        };
      }
      {
        # Picture-in-Picture flottant, en bas à droite, épinglé sur tous les espaces
        match.title = "^(Picture-in-Picture|Picture in picture)$";
        default_floating = true;
        default_maximize = false;
        default_pinned = true;
        default_position = {
          x = 20;
          y = 20;
          anchor = "bottom_right";
        };
      }
    ];

    # Règles des surfaces du shell (barre, panneaux, OSD Noctalia…)
    layer_rule = [
      {
        # Flou derrière la barre, les panneaux, notifications et widgets Noctalia
        match.namespace = "^noctalia-(bar-[^\"]+|notification|dock|panel|attached-panel|osd|desktop-widget-[^\"]*)$";
        blur = true;
        blur_ignore_alpha = 0.5;
        blur_popups = true;
      }
      {
        # Ceux qui passent au-dessus des fenêtres floutent le contenu réel, pas le fond d'écran
        match.namespace = "^noctalia-(notification|dock|panel|attached-panel|osd)$";
        blur_optimized = false;
      }
    ];
  };
}
