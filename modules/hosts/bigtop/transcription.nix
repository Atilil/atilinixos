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
      ];

      environment.variables.TRANSCRIPTION_LIBRARY_PATH = lib.makeLibraryPath [
        "/run/opengl-driver"
        pkgs.stdenv.cc.cc.lib
        pkgs.zlib
      ];
    };
  };
}
