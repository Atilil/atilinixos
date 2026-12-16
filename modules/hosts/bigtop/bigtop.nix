{den, ...}: {
  den.aspects.bigtop = {
    includes = with den; [
      batteries.hostname
      aspects.sops
      aspects.core
      aspects.security
      aspects.docker
      aspects.packages
      aspects.audio
      aspects.bluetooth
      aspects.power
      aspects.greeter
      aspects.clavier
      aspects.file-manager
      aspects.gaming
    ];

    os = {
      config,
      pkgs,
      ...
    }: let
      hdaFw = pkgs.writeText "hda-jack-retask.fw" ''
        [codec]
        0x10ec0897 0x1458a194 0

        [pincfg]
        0x1a 0x01014010
      '';
      hdaFwPkg = pkgs.runCommand "hda-jack-retask-fw" {} ''
        install -Dm644 ${hdaFw} $out/lib/firmware/hda-jack-retask.fw
      '';
    in {
      imports = [./_base.nix];

      boot = {
        tmp.cleanOnBoot = true;
        extraModprobeConfig = "options snd-hda-intel patch=hda-jack-retask.fw,hda-jack-retask.fw,hda-jack-retask.fw,hda-jack-retask.fw";
      };

      networking.firewall.enable = true;
      # yoann only: same layout as users/yoann/keyboard.nix, for greeter and console.
      services.xserver.xkb = {
        layout = "us,us";
        variant = "intl,";
        options = "grp:win_space_toggle,eurosign:e";
      };
      sops.secrets.nas_ext_smb_credentials = {};
      users.mutableUsers = false;
      users.users.root.hashedPasswordFile = config.sops.secrets.root_password.path;

      hardware.firmware = [hdaFwPkg];

      machine.outputs = {
        "LG Electronics 38GN950 307NTDV46930" = {
          width = 3840;
          height = 1600;
          refresh = 144;
          primary = true;
        };
        "LG Electronics 38GL950G #ASPI8t0uCzLd" = {
          width = 3840;
          height = 1600;
          refresh = 60;
          y = -1600;
          onDemand = true;
        };
      };
    };
  };
}
