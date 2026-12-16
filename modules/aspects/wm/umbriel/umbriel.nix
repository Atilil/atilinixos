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
      imports = [inputs.umbriel.homeModules.default];
      programs.umbriel = {
        enable = true;
        settings.general = {
          # Programmes lancés au démarrage de la session (messageries : comms.nix)
          autostart = [
            "noctalia"
            # --autostart is the only switch that starts Bitwarden hidden in the tray.
            "bitwarden --autostart"
          ];
        };
      };
    };
  };
}
