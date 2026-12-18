# Rootless Podman with NVIDIA GPUs exposed through CDI, for the transcription
# specialisation only. Containers request the GPU as the CDI device `nvidia.com/gpu=all`.
{pkgs, ...}: {
  virtualisation.podman.enable = true;

  # Regenerated from the running driver at boot and whenever the nvidia device appears.
  hardware.nvidia-container-toolkit.enable = true;

  # `podman compose` delegates to the first provider found on PATH.
  environment.systemPackages = [pkgs.docker-compose];

  # Docker clients reach the rootless socket that the podman module activates per user.
  environment.extraInit = ''
    if [ -z "$DOCKER_HOST" -a -n "$XDG_RUNTIME_DIR" ]; then
      export DOCKER_HOST="unix://$XDG_RUNTIME_DIR/podman/podman.sock"
    fi
  '';
}
