# Local transcription on bigtop

Both the regular desktop and the `transcription` specialisation accept
`ssh yoann@bigtop` from the admin network (`10.86.0.0/16`) using the configured
admin key. SSH accepts neither root nor password logins. Use a system-wide
NetworkManager connection that comes up before login.

To boot once without the desktop, Home Manager or network shares, run
`sudo bootctl list` over SSH and copy the `transcription` entry ID for the
desired generation. Run `sudo systemctl reboot --boot-loader-entry=<ID>`,
then reconnect over SSH. This leaves Windows as the default boot entry.

As `yoann`, transfer just the runtime files from the development machine.
Run in Bash from `retranscription`. Continue only if `diff` exits successfully:

```bash
rev=5d46c712498b7e0e4e335a2b46a17ae265d28f8d
git archive "$rev" gpu_cli.py transcribe.py requirements.txt |
  ssh yoann@bigtop 'umask 077; mkdir ~/transcription-239 && cd ~/transcription-239 && tar xf -'
diff <(git rev-parse "$rev:gpu_cli.py" "$rev:transcribe.py" "$rev:requirements.txt") \
     <(ssh yoann@bigtop 'cd ~/transcription-239 && git hash-object gpu_cli.py transcribe.py requirements.txt')
```

Run the remaining commands on bigtop in the project directory. Keep
recordings and results under `local/`.

## Prepare online

```bash
uv venv --python /run/current-system/sw/bin/python3.12
uv pip sync --python .venv/bin/python requirements.txt
uv pip check --python .venv/bin/python
transcription --help

mkdir -p local
curl -fL https://archive.org/download/miserables_t3_1108_librivox/lesmiserables_t3_01_hugo.mp3 -o local/sample.mp3
echo '2f18387dbd597772887c56912fae8b27cef3e2fd  local/sample.mp3' | sha1sum -c -
transcription --download
```

Check that the printed snapshot path under `~/.cache/huggingface/hub`
ends in `edaa852ec7e145841d8ffdb056a99866b5f0a478` for
`Systran/faster-whisper-large-v3`. Keep this cache and use the same account
for inference. No virtual environment activation or shell exports are needed.
Only `transcription` sets the library path: NixOS provides the NVIDIA driver
and NVML, C++ runtime and zlib; the locked wheels provide cuBLAS and cuDNN.

## Run from the local model cache

For a headless trial over SSH, keep networking connected. The CLI sets
`HF_HUB_OFFLINE=1` and loads the pinned snapshot with `local_files_only=True`.
This tests local model loading, not network isolation. For a disconnected
trial, log in at the local console before disconnecting networking.
Use an otherwise idle GPU and a new output directory for each trial.

```bash
nvidia-smi
transcription local/sample.mp3 local/trial-01
nvidia-smi
```

Check `transcript.json` for intelligible French and chronological timestamps
against the public LibriVox sample. Check `report.json` for the pinned model,
CUDA FP16, RTX 4080, positive process peak VRAM and mean GPU utilization.
Compare both `nvidia-smi` readings: the inference process should be gone and
memory back near baseline. Record the nixpkgs revision, offline status,
report, transcript check and memory release in the project's trial log.

## Check without a GPU

After preparing the environment and sample, skip `--download` and run the
same transcription command with an unused output path. Expect exit status
1, `CUDA unavailable; CPU fallback refused` and no output directory.
This checks startup and refusal only; the offline trial requires bigtop.

## Run GPU containers

The specialisation runs rootless Podman with `docker-compose` as the
`podman compose` provider. Docker clients use the per-user Podman socket
through `DOCKER_HOST`. At boot, NVIDIA Container Toolkit writes a CDI
specification from the running driver. As `yoann`, check
that a container sees the RTX 4080:

```bash
podman run --rm --device nvidia.com/gpu=all docker.io/library/ubuntu:24.04 nvidia-smi
```

Request the GPU in a compose file with the CDI device, not `gpus: all`:

```yaml
services:
  whisper:
    devices:
      - nvidia.com/gpu=all
```

Neither provider turns `gpus: all` into a GPU for Podman. `docker-compose`
sends a device request without the `cdi` driver, which the Podman API
ignores, and `podman-compose` reads only `deploy.resources.reservations.devices`.

Lingering keeps `yoann`'s user manager running without a session, so
rootless containers survive SSH logout. At boot, the user `podman-restart`
service starts the containers whose restart policy is `always` or
`unless-stopped`.
