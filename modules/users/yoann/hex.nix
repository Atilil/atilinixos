_: {
  den.aspects.yoann.homeManager.programs.hex = {
    autostart = true;
    systemdTarget = "umbriel-session.target";
    model = "parakeet_v3";
    language = "fr";
    installModel = true;
    # Bound through the GlobalShortcuts portal. Home row mods break hold
    # detection, so the shortcut toggles dictation instead.
    shortcut = "option+space";
    settings = {
      shortcut_mode = "toggle";
      history_retention = "off";
      release_microphone_while_idle = true;
    };
  };
}
