_: {
  den.aspects.bigtop.os = {
    specialisation.transcription.configuration = {
      lib,
      pkgs,
      ...
    }: {
      environment.systemPackages = [
        (pkgs.linkFarm "transcription-python" {
          "bin/python3.12" = "${pkgs.python312}/bin/python3.12";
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

            for dir in "$PWD"/.venv/lib/python3.12/site-packages/nvidia/*/lib; do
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
