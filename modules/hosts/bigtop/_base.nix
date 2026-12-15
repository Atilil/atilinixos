{
  config,
  pkgs,
  ...
}: let
  adminNet = "10.86.0.0/16";
in {
  imports = [./_hardware.nix];

  services.openssh = {
    enable = true;
    openFirewall = false;
    authorizedKeysInHomedir = false;
    settings = {
      AllowUsers = ["yoann"];
      PermitRootLogin = "no";
      AuthenticationMethods = "publickey";
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
    };
  };

  networking.firewall =
    if config.networking.nftables.enable
    then {
      extraInputRules = ''
        ip saddr ${adminNet} tcp dport 22 accept
      '';
    }
    else {
      extraCommands = ''
        iptables -A nixos-fw -p tcp -s ${adminNet} --dport 22 -j nixos-fw-accept
      '';
    };

  boot.loader = {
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
      # Windows stays the default entry.
      extraInstallCommands = ''
        ${pkgs.gnused}/bin/sed -i 's|^default .*|default windows.conf|' /boot/loader/loader.conf
      '';
    };
    efi = {
      canTouchEfiVariables = true;
      efiSysMountPoint = "/boot";
    };
  };

  fileSystems = {
    "/" = {
      device = "/dev/disk/by-label/NIXROOT";
      fsType = "ext4";
    };
    "/boot" = {
      device = "/dev/disk/by-label/NIXBOOT";
      fsType = "vfat";
    };
  };
  swapDevices = [
    {
      device = "/var/lib/swapfile";
      size = 16 * 1024;
    }
  ];

  services.xserver.videoDrivers = ["nvidia"];
  hardware.graphics.enable = true;
  hardware.nvidia = {
    modesetting.enable = true;
    open = true;
  };
}
