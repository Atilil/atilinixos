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
    in {
      imports = [
        ./_base.nix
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
        firewall.extraInputRules = ''
          ip saddr 10.86.0.0/16 tcp dport 22 accept
        '';
      };

      sops = {
        inherit (parent.sops) defaultSopsFile;
        age.sshKeyPaths = parent.sops.age.sshKeyPaths;
        secrets.root_password.neededForUsers = true;
        secrets.yoann_password.neededForUsers = true;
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

      environment.systemPackages = [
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
