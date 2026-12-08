{
  den,
  config,
  ...
}: let
  inherit (config.flake.lib) adminSshKey;
in {
  # Host entity whose module is bigtop's `ai` specialisation: bigtop-base plus what is declared
  # below, nothing inherited from the desktop. hostName keeps the hostname and the sops lookup
  # (keyed by hostName) identical to bigtop's.
  den.hosts.x86_64-linux.bigtop-ai.hostName = "bigtop";

  den.aspects = {
    bigtop-ai = {
      # Universal host defaults it does not want: no boot splash, and no home-manager (no den user here).
      excludes = [
        den.aspects.plymouth
        den.aspects.home-manager
      ];

      includes = with den.aspects; [
        bigtop-base
        ssh
      ];

      os = {
        config,
        pkgs,
        ...
      }: {
        hardware.nvidia.nvidiaPersistenced = true;

        # The desktop leaves llama-server stopped; here it is the whole point of the machine.
        local.llm.autostart = true;

        # Declared by hand: the den user aspect would pull the whole desktop in.
        users.users.yoann = {
          isNormalUser = true;
          shell = pkgs.zsh;
          extraGroups = ["wheel" "networkmanager" "docker"];
          hashedPasswordFile = config.sops.secrets.yoann_password.path;
          openssh.authorizedKeys.keys = [adminSshKey];
        };
      };
    };

    # Selected by hand from the systemd-boot menu; Windows stays the default entry.
    bigtop.os.specialisation.ai = {
      inheritParentConfig = false;
      configuration = den.hosts.x86_64-linux.bigtop-ai.mainModule;
    };
  };
}
