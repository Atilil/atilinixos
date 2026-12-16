_: {
  den.aspects.umbriel.homeManager = {
    osConfig,
    lib,
    pkgs,
    ...
  }: let
    # Left to right, as the columns must appear in `comms`
    apps = [
      {
        command = "thunderbird";
        appId = "thunderbird";
      }
      {
        command = "Telegram";
        appId = "org.telegram.desktop";
      }
      {
        command = "vesktop";
        appId = "vesktop";
      }
      {
        command = "zapzap";
        appId = "com.rtosta.zapzap";
      }
    ];

    # A window that opens without focus joins the column after the first window
    # of its workspace, not the last: after the first app, launching the others
    # in reverse order lays them out left to right.
    launchOrder = [(lib.head apps)] ++ lib.reverseList (lib.tail apps);

    appIdPattern = "^(${lib.concatMapStringsSep "|" (a: lib.escapeRegex a.appId) apps})$";

    primaryOutput =
      lib.findFirst (name: osConfig.machine.outputs.${name}.primary) null
      (lib.attrNames osConfig.machine.outputs);

    launcher = pkgs.writeShellApplication {
      name = "umbriel-comms-autostart";
      runtimeInputs = [pkgs.jq pkgs.coreutils];
      text = ''
        # Thunderbird crashes if outputs change while it starts: wait for the
        # login lid event (outputs.nix), then for the output set to settle.
        socket="$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY"
        if compgen -G '/proc/acpi/button/lid/*/state' >/dev/null; then
          for _ in $(seq 15); do
            [[ "$XDG_RUNTIME_DIR/umbriel-lid-settled" -nt $socket ]] && break
            sleep 1
          done
        fi

        previous=""
        stable=0
        for _ in $(seq 15); do
          current=$(umbriel outputs --json | jq -c '[.[] | select(.enabled) | .name] | sort')
          if [[ $current == "$previous" ]]; then
            stable=$((stable + 1))
            ((stable >= 5)) && break
          else
            stable=0
            previous=$current
          fi
          sleep 1
        done

        # Each app starts once the previous window is up. The timeouts keep the
        # sequence within the 60 s of `match.at_startup` in the usual case: past
        # them a late window takes focus. A missing app delays the next by 10 s.
        while (($# >= 2)); do
          command=$1
          app_id=$2
          shift 2
          umbriel msg spawn "$command" >/dev/null
          for _ in $(seq 20); do
            umbriel windows --json | jq -e --arg a "$app_id" 'any(.[]; .app_id == $a)' >/dev/null && break
            sleep 0.5
          done
        done
      '';
    };
    launcherArgs = lib.concatMapStringsSep " " (a: "${lib.escapeShellArg a.command} ${lib.escapeShellArg a.appId}") launchOrder;
  in {
    programs.umbriel.settings = {
      workspace = [
        ({
            name = "comms";
            layout.mode = "scrolling";
          }
          // lib.optionalAttrs (primaryOutput != null) {
            home_output = primaryOutput;
          })
      ];

      window_rule = [
        {
          # Messageries et courrier s'ouvrent toujours dans comms, même relancés à la main
          match.app_id = appIdPattern;
          default_workspace = "comms";
        }
        {
          # Au login, ils remplissent comms sans y entraîner la session
          match.app_id = appIdPattern;
          match.at_startup = true;
          default_focused = false;
          focus_on_activate = false;
        }
      ];

      general.autostart = ["${lib.getExe launcher} ${launcherArgs}"];

      keybinds = {
        # Aller sur l'espace comms
        "Mod+C" = "workspace-switch comms";
        # Envoyer la fenêtre active sur comms
        "Mod+Shift+C" = "window-move-to-workspace comms";
      };
    };
  };
}
