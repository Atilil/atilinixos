_: {
  den.aspects.ai.homeManager = {
    config,
    lib,
    pkgs,
    ...
  }: let
    # Runs a coding agent that outlives its terminal window. The session name comes
    # from the directory, so a copied kitty session never attaches to another project.
    agentSession = pkgs.writeShellApplication {
      name = "agent-session";
      runtimeInputs = [config.services.shpool.package];
      text = ''
        if (($# != 1)); then
          echo "usage: agent-session <claude|pi>" >&2
          exit 2
        fi
        agent="$1"
        project="''${PWD#"$HOME"/}"

        # shpool starts from an empty environment: zsh restores the session
        # variables through zshenv, then direnv loads the project.
        exec shpool attach --force --dir . \
          --cmd "${lib.getExe pkgs.zsh} -c 'exec direnv exec . $agent --continue'" \
          "''${project//\//-}-$agent"
      '';
    };
  in {
    home.packages = [agentSession];

    services.shpool = {
      enable = true;
      # Graphical session variables that zshenv cannot restore
      settings.forward_env = [
        "COLORTERM"
        "DBUS_SESSION_BUS_ADDRESS"
        "DISPLAY"
        "KITTY_WINDOW_ID"
        "WAYLAND_DISPLAY"
        "XDG_CURRENT_DESKTOP"
        "XDG_SESSION_TYPE"
      ];
    };

    systemd.user.services.shpool = {
      # Restarting the daemon on a switch would kill every running agent
      Unit.X-SwitchMethod = "keep-old";
      # One process killed for memory must not take the other agents down
      Service.OOMPolicy = "continue";
    };
  };
}
