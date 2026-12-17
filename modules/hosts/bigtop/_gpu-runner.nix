# Registered on yoann/retranscription only: the UUID comes from that repository's
# runner settings. bigtop is not always on, so jobs targeting `gpu` must stay optional.
{
  config,
  lib,
  pkgs,
  ...
}: let
  data = "/var/lib/retranscription-gpu";
  libraries = lib.makeLibraryPath [
    "/run/opengl-driver"
    pkgs.stdenv.cc.cc.lib
    pkgs.zlib
  ];
in {
  systemd.tmpfiles.rules = [
    "d ${data} 0755 root root -"
    "d ${data}/audio 0755 yoann users -"
    "d ${data}/models 0755 yoann users -"
  ];

  sops.secrets.forgejo_runner_gpu_token = {};

  services.forgejo-runner.instances.gpu = {
    enable = true;
    settings = {
      # Git ignores checkout's includeIf.gitdir through the DynamicUser state symlink.
      host.workdir_parent = "/var/tmp/forgejo-gpu";
      runner.labels = ["gpu:host"];
      runner.envs = {
        GPU_TEST_DATA = data;
        LD_LIBRARY_PATH = libraries;
        UV_PYTHON_DOWNLOADS = "never";
      };
      server.connections.default = {
        url = "https://forge.macopla.com/";
        uuid = "d9901074-30d7-4a92-938b-46d8fcfa44af";
      };
    };
    secrets.server.connections.default.token_url = config.sops.secrets.forgejo_runner_gpu_token.path;
    # Setting this replaces the module default, which is repeated before the NVIDIA tools.
    hostPackages = with pkgs; [
      bash
      coreutils
      curl
      gawk
      gnused
      just
      nodejs
      python312
      uv
      wget
      config.hardware.nvidia.package.bin
    ];
  };

  systemd.services.forgejo-runner-gpu = {
    # CUDA programs look up libcuda here; the service PATH and environment exclude system paths.
    environment.LD_LIBRARY_PATH = libraries;
    serviceConfig.ReadOnlyPaths = [data];
    # Host-mode jobs must not read /home; DynamicUser alone leaves it read-only.
    serviceConfig.ProtectHome = true;
  };
}
