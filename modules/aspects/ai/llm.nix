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
        # 127.0.0.1:8080 by default, firewall untouched.
        extraFlags = [
          # One model resident at a time: 16 GB of VRAM.
          "--models-max"
          "1"
        ];
      };

      systemd.services.llama-cpp = {
        wantedBy = lib.mkIf (!cfg.autostart) (lib.mkForce []);
        # The NVIDIA driver maps executable memory for shader compilation.
        serviceConfig.MemoryDenyWriteExecute = lib.mkForce false;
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
