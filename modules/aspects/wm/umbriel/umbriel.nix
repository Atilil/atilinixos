{
  den,
  inputs,
  ...
}: {
  flake-file.inputs.umbriel.url = "github:noctalia-dev/umbriel/cachix";
  den.aspects.umbriel = {
    includes = [
      den.aspects.desktop-theme
      den.aspects.luciole
      den.aspects.noctalia
    ];

    # Registers the session for the greeter and installs the portal
    os = {
      imports = [inputs.umbriel.nixosModules.default];
      programs.umbriel.enable = true;
    };

    homeManager = {
      osConfig,
      lib,
      ...
    }: {
      imports = [inputs.umbriel.homeModules.default];
      programs.umbriel = {
        enable = true;
        settings = {
          general = {
            # Programmes lancés au démarrage de la session
            autostart = [
              "noctalia"
              "bitwarden"
              "Telegram"
              "vesktop"
              "zapzap"
              "thunderbird"
            ];
          };

          appearance.blur = {
            # Rayon du flou (plus petit que le défaut interne)
            radius = 3;
          };

          input.keyboard = {
            # Active le verrouillage numérique au démarrage
            numlock_toggle = true;
          };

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
            # Focus sur la fenêtre suivante
            "Mod+F1" = "window-focus-next";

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

          output =
            lib.mapAttrs (_name: o: {
              mode = "${toString o.width}x${toString o.height}@${toString o.refresh}";
              position = [o.x o.y];
              inherit (o) scale;
              focus_at_startup = o.primary;
            })
            osConfig.machine.outputs;

          layout = {
            # Largeurs proposées par Mod+R (fractions de l'écran)
            extent_presets = [0.333 0.5 0.667];
            # Largeur initiale des nouvelles fenêtres en disposition défilante
            scrolling.default_extent_fraction = 0.5;
          };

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
              # Picture-in-Picture flottant, en bas à droite, épinglé sur tous les espaces
              match.app_id = "^[Tt]hunderbird$";
              match.title = "Mozilla Thunderbird$";
            }
            {
              # Thunderbird always open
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

          # Coin supérieur gauche : ouvre la vue d'ensemble après 500 ms
          hot_corners.top_left = {
            enabled = true;
            delay_ms = 500;
            action = "overview-open";
          };
        };
      };
    };
  };
}
