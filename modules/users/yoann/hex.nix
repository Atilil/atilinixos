_: {
  den.aspects.yoann.homeManager = {
    programs.hex = {
      autostart = true;
      systemdTarget = "umbriel-session.target";
      model = "parakeet_v3";
      language = "fr";
      installModel = true;
      settings = {
        history_retention = "off";
        release_microphone_while_idle = true;
      };
    };

    programs.umbriel.settings.keybinds."Mod+D" = {
      action = "spawn hex dictation toggle";
      repeat = false;
    };
  };
}
