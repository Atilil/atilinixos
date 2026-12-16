_: {
  den.aspects.umbriel.homeManager.programs.umbriel.settings = {
    keybinds = {
      # --- Applications et session ---
      # Ouvre un terminal
      "Mod+Return" = {
        action = "spawn kitty";
        repeat = false;
      };
      # Mod seul : ouvre le lanceur Noctalia
      "Mod" = "spawn noctalia msg panel-toggle launcher";
      # Ferme la fenêtre active
      "Mod+Q" = {
        action = "window-close";
        repeat = false;
      };
      # Quitte la session
      "Mod+Escape" = "session-quit";
      # Rend les raccourcis au compositeur quand une appli (VM…) les capture
      "Mod+Shift+Escape" = {
        action = "shortcuts-inhibit-toggle";
        allow_when_inhibited = true;
        repeat = false;
      };

      # --- Touches multimédia (via Noctalia pour l'OSD, actives même verrouillé) ---
      # Volume +
      "XF86AudioRaiseVolume" = {
        action = "spawn noctalia msg volume-up";
        allow_when_locked = true;
      };
      # Volume -
      "XF86AudioLowerVolume" = {
        action = "spawn noctalia msg volume-down";
        allow_when_locked = true;
      };
      # Coupe le son
      "XF86AudioMute" = {
        action = "spawn noctalia msg volume-mute";
        allow_when_locked = true;
        repeat = false;
      };
      # Lecture / pause
      "XF86AudioPlay" = {
        action = "spawn noctalia msg media toggle";
        allow_when_locked = true;
        repeat = false;
      };
      # Piste suivante
      "XF86AudioNext" = {
        action = "spawn noctalia msg media next";
        allow_when_locked = true;
      };
      # Piste précédente
      "XF86AudioPrev" = {
        action = "spawn noctalia msg media previous";
        allow_when_locked = true;
      };
      # Luminosité +
      "XF86MonBrightnessUp" = {
        action = "spawn noctalia msg brightness-up";
        allow_when_locked = true;
      };
      # Luminosité -
      "XF86MonBrightnessDown" = {
        action = "spawn noctalia msg brightness-down";
        allow_when_locked = true;
      };

      # --- Focus et déplacement ---
      # Focus vers la gauche / bas / haut / droite (flèches)
      "Mod+Left" = "window-focus-left";
      "Mod+Down" = "window-focus-down";
      "Mod+Up" = "window-focus-up";
      "Mod+Right" = "window-focus-right";
      # Idem en style vim (h j k l)
      "Mod+H" = "window-focus-left";
      "Mod+J" = "window-focus-down";
      "Mod+K" = "window-focus-up";
      "Mod+L" = "window-focus-right";
      # Deplace vers la gauche / bas / haut / droite (flèches)
      "Mod+Shift+Left" = "column-move-left";
      "Mod+Shift+Down" = "window-move-down";
      "Mod+Shift+Up" = "window-move-up";
      "Mod+Shift+Right" = "column-move-right";
      # Idem en style vim (h j k l)
      "Mod+Shift+H" = "column-move-left";
      "Mod+Shift+J" = "window-move-down";
      "Mod+Shift+K" = "window-move-up";
      "Mod+Shift+L" = "column-move-right";

      # --- État des fenêtres et disposition ---
      # Bascule flottante / en mosaïque
      "Mod+T" = {
        action = "window-toggle-floating";
        repeat = false;
      };
      # Passe le focus entre fenêtres flottantes et en mosaïque
      "Mod+Shift+T" = {
        action = "window-focus-switch-floating";
        repeat = false;
      };
      # Épingle la fenêtre (visible sur tous les espaces de travail)
      "Mod+P" = {
        action = "window-toggle-pinned";
        repeat = false;
      };
      # Agrandit jusqu'aux bords de l'écran (sans marges ni bordures)
      "Mod+M" = {
        action = "window-toggle-maximize-to-edges";
        repeat = false;
      };
      # Plein écran
      "Mod+F" = {
        action = "window-toggle-fullscreen";
        repeat = false;
      };
      # Agrandit dans la disposition (garde barres et marges)
      "Mod+Ctrl+F" = {
        action = "window-toggle-maximize";
        repeat = false;
      };
      # Fait défiler les largeurs prédéfinies (layout.extent_presets)
      "Mod+R" = "window-cycle-primary-extent";
      # Idem en sens inverse
      "Mod+Shift+R" = "window-cycle-primary-extent-back";
      # Réduit / agrandit la largeur de 2 %
      "Mod+Minus" = "window-modify-primary-extent -0.02";
      "Mod+Equal" = "window-modify-primary-extent +0.02";
      # Réduit / agrandit la hauteur de 2 %
      "Mod+Ctrl+Minus" = "window-modify-secondary-extent -0.02";
      "Mod+Ctrl+Equal" = "window-modify-secondary-extent +0.02";
      # Absorbe la fenêtre dans la colonne de gauche / droite
      "Mod+Comma" = "window-consume-left";
      "Mod+Period" = "window-consume-right";
      # Attire dans la colonne la fenêtre de gauche / droite
      "Mod+Ctrl+H" = "window-consume-or-expel-left";
      "Mod+Ctrl+L" = "window-consume-or-expel-right";
      # Transforme la colonne en groupe d'onglets
      "Mod+W" = {
        action = "column-toggle-tabbed";
        repeat = false;
      };
      # Onglet suivant / précédent
      "Mod+Alt+Right" = "column-focus-tab-next";
      "Mod+Alt+Left" = "column-focus-tab-previous";
      "Mod+Alt+L" = "column-focus-tab-next";
      "Mod+Alt+H" = "column-focus-tab-previous";
      # Molette : focus à gauche / droite
      "Mod+WheelUp" = "window-focus-left";
      "Mod+WheelDown" = "window-focus-right";
      # Vue d'ensemble des espaces de travail
      "Mod+O" = {
        action = "overview-toggle";
        repeat = false;
      };
      # Vue étalée : toutes les fenêtres de tous les espaces côte à côte
      "Mod+Shift+O" = {
        action = "overview-toggle spread";
        repeat = false;
      };

      # --- Outputs (flèches seulement : Mod+Ctrl+H/L absorbe ou expulse) ---
      # Focus sur l'output voisin
      "Mod+Ctrl+Left" = "output-focus-left";
      "Mod+Ctrl+Down" = "output-focus-down";
      "Mod+Ctrl+Up" = "output-focus-up";
      "Mod+Ctrl+Right" = "output-focus-right";
      # Envoie la fenêtre active sur l'output voisin
      "Mod+Ctrl+Shift+Left" = {
        action = "window-move-to-output-left";
        repeat = false;
      };
      "Mod+Ctrl+Shift+Down" = {
        action = "window-move-to-output-down";
        repeat = false;
      };
      "Mod+Ctrl+Shift+Up" = {
        action = "window-move-to-output-up";
        repeat = false;
      };
      "Mod+Ctrl+Shift+Right" = {
        action = "window-move-to-output-right";
        repeat = false;
      };
      # Déplace l'espace actif, avec ses fenêtres, sur l'output voisin
      "Mod+Ctrl+Alt+Left" = {
        action = "workspace-move-to-output-left";
        repeat = false;
      };
      "Mod+Ctrl+Alt+Down" = {
        action = "workspace-move-to-output-down";
        repeat = false;
      };
      "Mod+Ctrl+Alt+Up" = {
        action = "workspace-move-to-output-up";
        repeat = false;
      };
      "Mod+Ctrl+Alt+Right" = {
        action = "workspace-move-to-output-right";
        repeat = false;
      };
      # Renvoie tous les espaces déplacés sur leur output d'attache
      "Mod+Ctrl+Alt+Return" = {
        action = "workspace-return-home --all";
        repeat = false;
      };

      # --- Espaces de travail ---
      # Aller à l'espace N
      "Mod+1" = "workspace-switch --index 1";
      "Mod+2" = "workspace-switch --index 2";
      "Mod+3" = "workspace-switch --index 3";
      "Mod+4" = "workspace-switch --index 4";
      "Mod+5" = "workspace-switch --index 5";
      "Mod+6" = "workspace-switch --index 6";
      "Mod+7" = "workspace-switch --index 7";
      "Mod+8" = "workspace-switch --index 8";
      "Mod+9" = "workspace-switch --index 9";
      # Envoyer la fenêtre sur l'espace N
      "Mod+Shift+1" = "window-move-to-workspace --index 1";
      "Mod+Shift+2" = "window-move-to-workspace --index 2";
      "Mod+Shift+3" = "window-move-to-workspace --index 3";
      "Mod+Shift+4" = "window-move-to-workspace --index 4";
      "Mod+Shift+5" = "window-move-to-workspace --index 5";
      "Mod+Shift+6" = "window-move-to-workspace --index 6";
      "Mod+Shift+7" = "window-move-to-workspace --index 7";
      "Mod+Shift+8" = "window-move-to-workspace --index 8";
      "Mod+Shift+9" = "window-move-to-workspace --index 9";

      # --- Scratchpad (fenêtres mises de côté) ---
      # Range la fenêtre dans le scratchpad
      "Mod+Shift+Backspace" = {
        action = "window-move-to-scratchpad";
        repeat = false;
      };
      # Affiche / masque le scratchpad
      "Mod+Backspace" = "scratchpad-toggle";
      # Sort la fenêtre du scratchpad
      "Mod+Ctrl+Backspace" = {
        action = "window-restore-from-scratchpad";
        repeat = false;
      };
      # Fenêtre suivante du scratchpad
      "Mod+Tab" = "scratchpad-focus-next";
    };
  };
}
