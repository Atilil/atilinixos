{inputs, ...}: {
  den.aspects.bigtop.os = {config, ...}: let
    parent = config;
  in {
    specialisation.transcription.inheritParentConfig = false;
    specialisation.transcription.configuration = {
      config,
      lib,
      modulesPath,
      pkgs,
      ...
    }: let
      python = pkgs.python312;
      interpreter = "bin/python${python.pythonVersion}";
      # The shared home keeps the desktop's .bashrc even without Home Manager activation.
      shell = parent.home-manager.users.yoann.programs;
    in {
      imports = [
        ./_base.nix
        ./_gpu-runner.nix
        ./_podman-gpu.nix
        "${modulesPath}/profiles/minimal.nix"
        inputs.sops-nix.nixosModules.sops
      ];

      time.timeZone = parent.time.timeZone;
      i18n.defaultLocale = parent.i18n.defaultLocale;
      system.stateVersion = parent.system.stateVersion;
      nixpkgs.config.allowUnfree = true;
      networking = {
        hostName = parent.networking.hostName;
        networkmanager.enable = true;
        nftables.enable = true;
      };

      # Read by nup in the shared .bashrc to switch this specialisation rather than the desktop.
      environment.etc.specialisation.text = "transcription";

      # Trust and caches as on the desktop, so `nh os switch --target-host` can copy signed paths.
      nix.settings = {
        inherit (parent.nix.settings) experimental-features trusted-users substituters trusted-public-keys connect-timeout;
      };

      # The upgrade rebuilds the whole host, desktop and this specialisation alike.
      # `flags` is not inherited: the parent's value already holds the module's --refresh and --flake.
      system.autoUpgrade = {
        inherit (parent.system.autoUpgrade) enable flake operation upgrade dates randomizedDelaySec runGarbageCollection;
        flags = ["--print-build-logs"];
      };
      systemd.services.nixos-upgrade = {
        serviceConfig = {
          inherit (parent.systemd.services.nixos-upgrade.serviceConfig) Nice CPUSchedulingPolicy IOSchedulingClass Restart RestartSec;
        };
        unitConfig = {
          inherit (parent.systemd.services.nixos-upgrade.unitConfig) StartLimitIntervalSec StartLimitBurst;
        };
      };
      # Root's forge deploy key, which the upgrade uses to fetch the private flake.
      programs.ssh = {
        inherit (parent.programs.ssh) extraConfig;
        knownHosts."[forge.macopla.com]:2222".publicKey = parent.programs.ssh.knownHosts."[forge.macopla.com]:2222".publicKey;
      };

      sops = {
        inherit (parent.sops) defaultSopsFile;
        age.sshKeyPaths = parent.sops.age.sshKeyPaths;
        secrets = {
          root_password.neededForUsers = true;
          yoann_password.neededForUsers = true;
          forge_deploy_key = {};
        };
      };
      users.mutableUsers = false;
      users.users = {
        root.hashedPasswordFile = config.sops.secrets.root_password.path;
        yoann = {
          isNormalUser = true;
          extraGroups = ["wheel" "video" "render"];
          hashedPasswordFile = config.sops.secrets.yoann_password.path;
          openssh.authorizedKeys.keys = parent.users.users.yoann.openssh.authorizedKeys.keys;
        };
      };

      environment.systemPackages = [
        shell.bat.package
        shell.direnv.package
        shell.eza.package
        shell.fzf.package
        shell.lazygit.package
        shell.starship.package
        shell.yazi.package
        shell.zoxide.package
        pkgs.nh
        pkgs.curl
        pkgs.gitMinimal
        (pkgs.linkFarm "transcription-python" {
          ${interpreter} = "${python}/${interpreter}";
        })
        pkgs.uv
        (pkgs.writeShellApplication {
          name = "transcription";
          runtimeEnv.LD_LIBRARY_PATH = lib.makeLibraryPath [
            "/run/opengl-driver"
            pkgs.stdenv.cc.cc.lib
            pkgs.zlib
          ];
          text = ''
            if [[ ! -f gpu_cli.py || ! -x .venv/bin/python ]]; then
              echo "Run transcription from the project root after preparing .venv." >&2
              exit 1
            fi

            for dir in "$PWD"/.venv/${python.sitePackages}/nvidia/*/lib; do
              if [[ -d "$dir" ]]; then
                LD_LIBRARY_PATH+=":$dir"
              fi
            done

            export HF_HUB_CACHE="$HOME/.cache/huggingface/hub"
            exec .venv/bin/python gpu_cli.py "$@"
          '';
        })
      ];
    };
  };
}
