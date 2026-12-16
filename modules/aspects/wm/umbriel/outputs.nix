_: {
  den.aspects.umbriel.homeManager = {
    osConfig,
    lib,
    pkgs,
    ...
  }: let
    # Umbriel lets an action remove the last enabled output, and a temporary
    # disable survives the output being unplugged: this wrapper only removes
    # an output when another one stays on the desktop, and ignores absent ones.
    outputSwitch = pkgs.writeShellApplication {
      name = "umbriel-output-switch";
      runtimeInputs = [pkgs.jq];
      text = ''
        action=''${1:-}
        output=''${2:-}
        case $action in
          # At login with the lid closed, lid_close runs before the DisplayLink
          # outputs show up: give them time to appear before giving up.
          off) attempts=10 ;;
          toggle) attempts=1 ;;
          *)
            echo "usage: umbriel-output-switch off|toggle <output>" >&2
            exit 2
            ;;
        esac

        for ((i = 1; i <= attempts; i++)); do
          outputs=$(umbriel outputs --json)
          state=$(jq -r --arg o "$output" \
            'first(.[] | select(.name == $o or .config_name == $o) | .enabled | tostring) // "absent"' \
            <<<"$outputs")
          others=$(jq --arg o "$output" \
            '[.[] | select(.enabled and .name != $o and .config_name != $o)] | length' \
            <<<"$outputs")
          if [[ $state != true ]] || ((others > 0)); then
            break
          fi
          if ((i < attempts)); then
            sleep 1
          fi
        done

        case $action:$state in
          *:true) ((others > 0)) && umbriel msg output-disable "$output" ;;
          toggle:false) umbriel msg output-enable "$output" ;;
        esac
        exit 0
      '';
    };
    outputSwitchExe = lib.getExe outputSwitch;

    onDemandOutput =
      lib.findFirst (name: osConfig.machine.outputs.${name}.onDemand) null
      (lib.attrNames osConfig.machine.outputs);
  in {
    programs.umbriel.settings = {
      output = lib.mapAttrs (_name: o:
        {
          mode = "${toString o.width}x${toString o.height}@${toString o.refresh}";
          position = [o.x o.y];
          inherit (o) scale;
          focus_at_startup = o.primary;
        }
        # Écran intégré du portable : chaque nouvelle colonne prend toute la largeur (monocle)
        // lib.optionalAttrs o.internal {
          layout.scrolling.default_extent_fraction = 1.0;
        })
      osConfig.machine.outputs;

      # Umbriel also runs the command matching the lid state at startup. The
      # marker tells comms.nix that the login lid event has been handled.
      events = {
        lid_close = "${outputSwitchExe} off eDP-1; touch \"$XDG_RUNTIME_DIR/umbriel-lid-settled\"";
        lid_open = "umbriel msg output-enable eDP-1; touch \"$XDG_RUNTIME_DIR/umbriel-lid-settled\"";
      };

      keybinds = lib.optionalAttrs (onDemandOutput != null) {
        "Mod+F1" = {
          action = "spawn ${outputSwitchExe} toggle '${onDemandOutput}'";
          repeat = false;
        };
      };
    };
  };
}
