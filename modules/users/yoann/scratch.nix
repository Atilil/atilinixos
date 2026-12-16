_: {
  den.aspects.yoann.homeManager = {config, ...}: let
    session = "kitty/scratch.kitty-session";
  in {
    xdg.configFile.${session}.text = ''
      new_tab [Tasks]
      launch --title=scratch-tasks kitten run-shell taskwarrior-tui

      new_tab [Shell]
      launch
    '';

    programs.umbriel.settings = {
      general.autostart = ["kitty --class scratch --session ${config.xdg.configHome}/${session}"];

      window_rule = [
        {
          # Kitty Tasks/Shell rangé dans le scratchpad dès son ouverture
          match.app_id = "^scratch$";
          default_scratchpad = "default";
          default_floating = true;
          default_floating_size = {
            width = 0.5;
            height = 0.4;
          };
        }
      ];
    };
  };
}
