{den, ...}: {
  den.aspects.shell = {
    includes = with den; [
      aspects.kitty
    ];
    homeManager = {
      config,
      flakePath,
      ...
    }: {
      programs.kitty = {
        enable = true;
        enableGitIntegration = true;
        font = {
          name = "JetBrainsMono NF";
          size = 12;
        };
        keybindings = {
          "kitty_mod+0" = "change_font_size all 0";
          "kitty_mod+." = "change_font_size all +2.0";
          # Maximise/restore the current window (stack layout)
          "kitty_mod+m" = "toggle_layout stack";
          # New window, same cwd (and same host/dir if source is an SSH session)
          "f1" = "new_window_with_cwd";
          "f12" = "close_session";
          # Also stop all the agents of the current session
          "shift+f12" = "kitten close_pane.py session";
          # Also stop the idle agents they show, and ask about the working ones
          "kitty_mod+w" = "kitten close_pane.py window";
          "kitty_mod+q" = "kitten close_pane.py tab";
          "f9" = "goto_session -1";
          # New tab, same cwd, joins the active session if any
          "ctrl+shift+t" = "new_tab_with_cwd";
          # Split side by side, stacked, or along the longest side
          "f4" = "launch --add-to-session=. --cwd=current --location=vsplit";
          "f5" = "launch --add-to-session=. --cwd=current --location=hsplit";
          "f6" = "launch --add-to-session=. --cwd=current --location=split";
        };

        settings = {
          cursor_shape = "block";
          cursor_blink_interval = 0;
          cursor_shape_unfocused = "hollow";
          cursor_trail = 1;
          cursor_trail_decay = "0.18 0.5";
          cursor_trail_start_threshold = 0;
          cursor_trail_color = "none";

          scrollback_lines = 5000;
          scrollbar = "never";
          progress_bar = "top";
          scrollback_pager = "nvim --cmd 'set eventignore=FileType' +'nnoremap q ZQ' +'call nvim_open_term(0, {})' +'set nomodified nolist' +'$' -";

          url_style = "dashed";
          detect_urls = true;
          underline_hyperlinks = "always";
          copy_on_select = "clipboard";
          clear_selection_on_clipboard_loss = true;
          paste_actions = "quote-urls-at-prompt,replace-dangerous-control-codes";
          strip_trailing_spaces = "smart";

          enable_audio_bell = false;
          # Must be > 0 for the bell-in-window shader event
          visual_bell_duration = "0.01";
          bell_on_tab = "";
          notify_on_cmd_finish = "unfocused 15";

          remember_window_size = false;

          # Only the splits layout honours the --location of F4, F5 and F6
          enabled_layouts = "splits,stack";
          window_border_width = "2pt";
          window_padding_width = 2;
          draw_minimal_borders = "true";
          confirm_os_window_close = 2;

          # tab_bar.py draws a session pill and process-named tabs
          tab_bar_style = "custom";
          tab_bar_edge = "top";
          tab_bar_min_tabs = 1;
          tab_powerline_style = "round";
          # Title is computed in tab_bar.py (icon + foreground process)
          tab_title_template = "{title}";
          # Not `session:~`: it also matches the last session opened with goto_session,
          # which a click on a notification leaves unchanged.
          tab_bar_filter = "session:.";

          dynamic_background_opacity = true;
          background_opacity = "1.0";

          # Order matters: dim after background
          custom_shaders = "bg-texture matrix-trail dim-inactive tab-slide bell-pulse";

          allow_remote_control = "yes";
          listen_on = "unix:@mykitty";
          allow_cloning = "ask";

          # Saves the open sessions for kitty-session-picker
          watcher = "autosave.py";
        };

        extraConfig = ''
          # Dynamic theming with noctalia
          include themes/noctalia.conf

          watcher close_pane.py
          watcher active_session_fix.py
          watcher previous_session.py

          # Better underline, default was very thin on my screen
          modify_font underline_position 3
          modify_font underline_thickness 125%

          # Seamless split navigation with nvim (smart-splits.nvim).
          map ctrl+j neighboring_window down
          map ctrl+k neighboring_window up
          map ctrl+h neighboring_window left
          map ctrl+l neighboring_window right
          map --when-focus-on var:IS_NVIM ctrl+j
          map --when-focus-on var:IS_NVIM ctrl+k
          map --when-focus-on var:IS_NVIM ctrl+h
          map --when-focus-on var:IS_NVIM ctrl+l

          # Seamless split resizing with nvim (smart-splits.nvim resize_*, amount=3).
          map alt+shift+j kitten relative_resize.py down  3
          map alt+shift+k kitten relative_resize.py up    3
          map alt+shift+h kitten relative_resize.py left  3
          map alt+shift+l kitten relative_resize.py right 3
          map --when-focus-on var:IS_NVIM alt+shift+j
          map --when-focus-on var:IS_NVIM alt+shift+k
          map --when-focus-on var:IS_NVIM alt+shift+h
          map --when-focus-on var:IS_NVIM alt+shift+l
        '';
      };

      xdg.configFile = {
        # Out-of-store to edit sessions without a rebuild
        sessions = {
          source =
            config.lib.file.mkOutOfStoreSymlink
            "${flakePath}/modules/aspects/shell/kitty/sessions";
          target = "kitty/sessions";
        };

        # Out-of-store to tweak shaders without a rebuild
        shaders = {
          source =
            config.lib.file.mkOutOfStoreSymlink
            "${flakePath}/modules/aspects/shell/kitty/shaders";
          target = "kitty/shaders";
        };

        # Seamless navigation between nvim and kitty
        navigation = {
          source = ./scripts/neighboring_window.py;
          target = "kitty/neighboring_window.py";
        };

        # Kitten required by smart-splits.nvim for resize_*
        resize = {
          source = ./scripts/relative_resize.py;
          target = "kitty/relative_resize.py";
        };

        autosave = {
          source = ./scripts/autosave.py;
          target = "kitty/autosave.py";
        };

        closePane = {
          source = ./scripts/close_pane.py;
          target = "kitty/close_pane.py";
        };

        activeSessionFix = {
          source = ./scripts/active_session_fix.py;
          target = "kitty/active_session_fix.py";
        };

        previousSession = {
          source = ./scripts/previous_session.py;
          target = "kitty/previous_session.py";
        };

        tabBar = {
          source = ./scripts/tab_bar.py;
          target = "kitty/tab_bar.py";
        };
      };
    };
  };
}
