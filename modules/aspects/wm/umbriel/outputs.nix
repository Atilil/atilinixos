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
        action=$1
        output=$2
        outputs=$(umbriel outputs --json)
        state=$(jq -r --arg o "$output" \
          'first(.[] | select(.name == $o or .config_name == $o) | .enabled | tostring) // "absent"' \
          <<<"$outputs")
        others=$(jq --arg o "$output" \
          '[.[] | select(.enabled and .name != $o and .config_name != $o)] | length' \
          <<<"$outputs")

        disable() {
          if ((others > 0)); then
            umbriel msg output-disable "$output"
          fi
        }

        case $action:$state in
          *:absent) ;;
          off:true | toggle:true) disable ;;
          toggle:false) umbriel msg output-enable "$output" ;;
          off:false) ;;
          *)
            echo "usage: umbriel-output-switch off|toggle <output>" >&2
            exit 2
            ;;
        esac
      '';
    };
    switch = lib.getExe outputSwitch;

    # The upper monitor of the desk, toggled on demand.
    topMonitor =
      lib.findFirst (lib.hasInfix "38GL950G") null
      (lib.attrNames osConfig.machine.outputs);
  in {
    programs.umbriel.settings = {
      output =
        lib.mapAttrs (_name: o: {
          mode = "${toString o.width}x${toString o.height}@${toString o.refresh}";
          position = [o.x o.y];
          inherit (o) scale;
          focus_at_startup = o.primary;
        })
        osConfig.machine.outputs;

      # Umbriel also runs the command matching the lid state at startup.
      events = {
        lid_close = "${switch} off eDP-1";
        lid_open = "umbriel msg output-enable eDP-1";
      };

      keybinds = lib.optionalAttrs (topMonitor != null) {
        "Mod+F1" = {
          action = "spawn ${switch} toggle '${topMonitor}'";
          repeat = false;
        };
      };
    };
  };
}
