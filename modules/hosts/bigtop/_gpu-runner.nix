# Forgejo runner for GPU jobs, registered on yoann/retranscription only.
# bigtop is not always on, so jobs targeting `gpu` must stay optional.
{
  config,
  pkgs,
  ...
}: {
  sops.secrets.forgejo_runner_gpu_token = {};

  services.forgejo-runner.instances.gpu = {
    enable = true;
    settings = {
      runner.labels = ["gpu:host"];
      server.connections.default = {
        url = "https://forge.macopla.com/";
        uuid = "d9901074-30d7-4a92-938b-46d8fcfa44af";
      };
    };
    secrets.server.connections.default.token_url = config.sops.secrets.forgejo_runner_gpu_token.path;
    hostPackages = with pkgs; [
      bash
      coreutils
      curl
      gawk
      gnused
      nodejs
      wget
      config.hardware.nvidia.package.bin
    ];
  };

  # The module's DynamicUser only makes /home read-only.
  systemd.services.forgejo-runner-gpu.serviceConfig.ProtectHome = true;
}
