{den, ...}: {
  # Everything the desktop session and the headless `ai` specialisation share.
  den.aspects.bigtop-base = {
    includes = with den; [
      batteries.hostname
      aspects.sops
      aspects.core
      aspects.security
      aspects.docker
      aspects.packages
      aspects.shell
      aspects.llm
    ];

    os = {
      config,
      pkgs,
      ...
    }: {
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
            extraEntries."windows.conf" = ''
              title Windows 11
              efi /EFI/Microsoft/Boot/bootmgfw.efi
              sort-key a_windows
            '';
            extraInstallCommands = ''
              ${pkgs.gnused}/bin/sed -i 's|^default .*|default windows.conf|' /boot/loader/loader.conf
            '';
          };
          efi = {
            canTouchEfiVariables = true;
            efiSysMountPoint = "/boot";
          };
        };
        tmp.cleanOnBoot = true;
      };

      networking.firewall.enable = true;
      services.xserver.videoDrivers = ["nvidia"];
      sops.secrets.nas_ext_smb_credentials = {};
      users.mutableUsers = false;
      users.users.root.hashedPasswordFile = config.sops.secrets.root_password.path;

      hardware = {
        graphics.enable = true;
        nvidia = {
          modesetting.enable = true;
          open = true;
        };
      };
    };
  };
}
