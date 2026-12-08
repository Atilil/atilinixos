{den, ...}: {
  # Graphical session and its plumbing: absent from the headless `ai` specialisation.
  # Hyprland itself comes from the yoann user aspect.
  den.aspects.bigtop-desktop = {
    includes = with den.aspects; [
      audio
      bluetooth
      power
      greeter
      clavier
      file-manager
      gaming
    ];

    os = {pkgs, ...}: let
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
      boot.extraModprobeConfig = "options snd-hda-intel patch=hda-jack-retask.fw,hda-jack-retask.fw,hda-jack-retask.fw,hda-jack-retask.fw";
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
          y = 1600;
        };
      };
    };
  };
}
