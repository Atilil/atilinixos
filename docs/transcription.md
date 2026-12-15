# Local transcription on bigtop

Boot the `transcription` specialisation. As your regular user, work from a
fresh local checkout of `retranscription` (tested at `5d46c71`). Bring the
code and `requirements.txt` to bigtop separately from the Nix configuration.
Keep recordings and results in the checkout's ignored `local/` directory.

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

## Qualify the RTX 4080 offline

Disconnect networking and use an otherwise idle GPU. Use a new output
directory for each trial.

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
