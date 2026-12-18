# Rootless Podman with NVIDIA GPUs for the transcription specialisation only;
# usage is in docs/transcription.md.
{pkgs, ...}: {
  virtualisation.podman.enable = true;

  # Rootless containers belong to the user manager: linger keeps it up without a session,
  # so podman-restart can bring back `restart: always` containers at boot.
  users.users.yoann.linger = true;
  systemd.user.services.podman-restart.wantedBy = ["default.target"];

  # The CDI spec comes from the running driver, so it cannot lag behind a driver update.
  hardware.nvidia-container-toolkit.enable = true;

  # The reference Compose implementation, so the application's compose files behave as under Docker.
  environment.systemPackages = [pkgs.docker-compose];

  # Points Docker clients at the per-user socket: podman.dockerSocket serves the rootful one.
  environment.extraInit = ''
    if [ -z "$DOCKER_HOST" ] && [ -n "$XDG_RUNTIME_DIR" ]; then
      export DOCKER_HOST="unix://$XDG_RUNTIME_DIR/podman/podman.sock"
    fi
  '';
}
