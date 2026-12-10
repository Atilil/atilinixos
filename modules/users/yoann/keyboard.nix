_: let
  # Both groups are "us", so this replaces the system keymap (the family
  # layout set in hosts/) in each compositor.
  layout = "us,us";
  variant = "intl,";
  options = "grp:win_space_toggle,eurosign:e";
in {
  den.aspects.yoann.homeManager = {
    wayland.windowManager.hyprland.settings.config.input = {
      kb_layout = layout;
      kb_variant = variant;
      kb_options = options;
    };
    programs.umbriel.settings.input.keyboard = {inherit layout variant options;};
  };
}
