{den, ...}: {
  den.aspects.laptop = {
    includes = with den; [
      batteries.hostname
      aspects.sops
      aspects.core
      aspects.security
      aspects.audio
      aspects.bluetooth
      aspects.displaylink
      aspects.fingerprint
      aspects.power
      aspects.docker
      aspects.packages
      aspects.greeter
      aspects.clavier
      aspects.file-manager
      aspects.gaming
    ];

    os = {
      config,
      pkgs,
      ...
    }: {
      machine.screen = {
        width = 1920;
        height = 1080;
      };

      imports = [
        ./_hardware.nix
      ];

      boot = {
        loader = {
          systemd-boot = {
            enable = true;
            editor = false;
            memtest86.enable = true;
            configurationLimit = 5;
          };
          efi.canTouchEfiVariables = true;
        };

        tmp.cleanOnBoot = true;

        # Early KMS for the plymouth aspect
        initrd.kernelModules = ["i915"];
      };

      machine.outputs = {
        "LG Electronics 38GN950 307NTDV46930" = {
          width = 3840;
          height = 1600;
          refresh = 60;
          primary = true;
        };
        "LG Electronics 38GL950G #ASPI8t0uCzLd" = {
          width = 3840;
          height = 1600;
          refresh = 30;
          y = 1600;
        };
      };

      networking.firewall.enable = true;

      services.openssh.enable = false;

      # Family layout (maria, audrey); yoann's own is in users/yoann/keyboard.nix.
      # The toggle lets him type his password at the greeter.
      services.xserver.xkb = {
        layout = "fr,us";
        variant = ",intl";
        options = "grp:win_space_toggle,eurosign:e";
      };

      # Plasma for audrey only: no Discover (changes go through the config), no X11 session.
      environment.plasma6.excludePackages = with pkgs.kdePackages; [
        discover
        kwin-x11
      ];

      # Whole cifs credentials file (username=/password= lines) as one multiline value.
      sops.secrets.nas_ext_smb_credentials = {};

      users.mutableUsers = false;
      users.users.root.hashedPasswordFile = config.sops.secrets.root_password.path;
    };
  };
}
