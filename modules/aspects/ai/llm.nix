_: {
  # Local inference with llama.cpp on the Vulkan backend. llama-server runs in router mode (no -m, only a
  # models directory): it starts with no model downloaded and loads/unloads GGUF files per request.
  den.aspects.llm.os = {
    config,
    lib,
    pkgs,
    ...
  }: let
    cfg = config.local.llm;
    # Outside the Nix store: GGUF files are multi-GB. Writable by the user, read by the service.
    modelsDir = "/var/lib/llm-models";
    # Fixed location of the LoadCredential= copy for this unit. The nixpkgs module escapes `%` and `$`
    # in ExecStart, so neither %d nor $CREDENTIALS_DIRECTORY can be used in extraFlags.
    apiKeyPath = "/run/credentials/llama-cpp.service/llm_api_key";
  in {
    options.local.llm.autostart = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Start llama-server at boot. Otherwise it is only started by hand (systemctl start llama-cpp).";
    };

    config = {
      services.llama-cpp = {
        enable = true;
        package = pkgs.llama-cpp-vulkan;
        inherit modelsDir;
        host = "0.0.0.0";
        openFirewall = true;
        extraFlags = [
          # One model resident at a time: 16 GB of VRAM.
          "--models-max"
          "1"
          # The router also forwards this flag to its child model processes, which read the same
          # file. /v1/models, /health and the web UI stay public in llama-server whatever the key.
          "--api-key-file"
          apiKeyPath
        ];
      };

      sops.secrets.llm_api_key = {};

      systemd.services.llama-cpp = {
        wantedBy = lib.mkIf (!cfg.autostart) (lib.mkForce []);
        # The NVIDIA driver maps executable memory for shader compilation.
        serviceConfig.MemoryDenyWriteExecute = lib.mkForce false;
        # The DynamicUser cannot read the root-owned sops file; systemd copies it into the unit's
        # private credentials directory.
        serviceConfig.LoadCredential = "llm_api_key:${config.sops.secrets.llm_api_key.path}";
      };

      systemd.tmpfiles.rules = ["d ${modelsDir} 0755 yoann users -"];

      environment.systemPackages = with pkgs; [
        llama-cpp-vulkan
        vulkan-tools
        python3Packages.huggingface-hub
      ];
    };
  };
}
