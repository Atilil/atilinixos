{
  config,
  den,
  lib,
  ...
}: let
  adminSshKey = config.flake.lib.adminSshKey;
  adminNet = "10.86.0.0/16";

  # Admin network only, on any interface (LAN or tunnel), when the vpn aspect's interface exists.
  # Open to all without it (VM, QEMU hostfwd).
  openTo = osConfig: ports:
    if osConfig.networking.wireguard.interfaces ? wg-home
    then {
      extraCommands = ''
        iptables -A nixos-fw -p tcp -s ${adminNet} -m multiport --dports ${lib.concatMapStringsSep "," toString ports} -j nixos-fw-accept
      '';
    }
    else {allowedTCPPorts = ports;};
in {
  den.aspects = {
    # Key-only SSH, for `nixos-rebuild --target-host root@<host>`; the laptop keeps openssh off.
    ssh.os = {config, ...}: {
      services.openssh = {
        enable = true;
        settings = {
          PasswordAuthentication = false;
          KbdInteractiveAuthentication = false;
          PermitRootLogin = "prohibit-password";
        };
      };

      # Admin key on root only.
      users.users.root.openssh.authorizedKeys.keys = [adminSshKey];

      networking.firewall = openTo config [22];
    };

    # Remote assistance for the ideapad: SSH plus RDP.
    remote-access = {
      includes = [den.aspects.ssh];
      os = {config, ...}: {
        # KRdp (RDP on the live session): its unit is preset-disabled, so start it with Plasma.
        # Per-user settings: the homeManager side below.
        systemd.user.services."app-org.kde.krdpserver" = {
          overrideStrategy = "asDropin";
          wantedBy = ["plasma-workspace.target"];
        };

        networking.firewall = openTo config [3389];
      };

      # Per-user KRdp config; users include this aspect to get it.
      homeManager = {
        pkgs,
        lib,
        ...
      }: {
        # KRdp per-user config (service: above). SystemUserEnabled logs in with the Linux
        # account: a KRdp-specific password would live in KWallet, not in Nix.
        programs.plasma.configFile."krdpserverrc".General = {
          Autostart = true;
          ListenPort = 3389;
          SystemUserEnabled = true;
          # Required to start; seeded by home.activation.krdpCertificate.
          Certificate = "/home/maria/.local/share/krdp/krdp.crt";
          CertificateKey = "/home/maria/.local/share/krdp/krdp.key";
        };

        # Self-signed TLS cert for KRdp, created once so the RDP fingerprint stays stable.
        home.activation.krdpCertificate = lib.hm.dag.entryAfter ["writeBoundary"] ''
          dir="$HOME/.local/share/krdp"
          if [ ! -s "$dir/krdp.crt" ] || [ ! -s "$dir/krdp.key" ]; then
            run mkdir -p "$dir"
            run ${pkgs.openssl}/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
              -subj "/CN=ideapad" -keyout "$dir/krdp.key" -out "$dir/krdp.crt"
            run chmod 600 "$dir/krdp.key"
          fi
        '';
      };
    };
  };
}
