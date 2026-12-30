_: {
  den.aspects.ai.homeManager = {
    config,
    lib,
    pkgs,
    ...
  }: let
    # Runs inside shpool. The record of an agent lives until the agent quits, so an
    # agent killed by a reboot can be reopened on its own conversation.
    agentRunner = pkgs.writeShellApplication {
      name = "agent-session-runner";
      text = ''
        record="$1"
        shift

        # Unlike `direnv exec`, this still starts the agent when .envrc is not allowed
        eval "$(direnv export bash)" || true

        status=0
        "$@" || status=$?

        # Above 128 a signal killed the agent, except 130 which is Ctrl+C
        if ((status <= 128 || status == 130)); then
          rm -f "$record"
        fi
        exit "$status"
      '';
    };

    # Runs a coding agent that outlives its terminal window
    agentSession = pkgs.writeShellApplication {
      name = "agent-session";
      runtimeInputs = [config.services.shpool.package pkgs.jq pkgs.procps pkgs.util-linux];
      text = ''
        usage() {
          echo "usage: agent-session <claude|pi>    start a new agent" >&2
          echo "       agent-session <name>         show an agent again" >&2
          echo "       agent-session stop <name>    stop an agent" >&2
          echo "       agent-session list           list the agents that no window shows" >&2
          exit 2
        }

        records="$HOME/.local/state/agent-session"

        is_running() {
          shpool list --json | jq -e --arg name "$1" 'any(.sessions[]; .name == $name)' >/dev/null
        }

        # Kitty saves this variable with the window (kitty/scripts/autosave.py)
        link_window() {
          printf '\e]1337;SetUserVar=AGENT_SESSION=%s\a' "$(printf '%s' "$1" | base64 -w0)"
        }
        unlink_window() {
          printf '\e]1337;SetUserVar=AGENT_SESSION\a'
        }

        stop_agent() {
          local name="$1" runner status=0
          # The runner leads a terminal session that also contains the agent
          runner="$(pgrep -f "^[^ ]+ [^ ]+/agent-session-runner $records/$name ")" || true

          # Without its record, the agent counts as quit and is not reopened
          rm -f "$records/$name"
          shpool kill "$name" || status=$?
          [[ -n "$runner" ]] || return "$status"

          # shpool only kills the runner, and an agent can hang while it shuts down.
          # Pi gives its own cleanup up to 5 seconds.
          local deadline=$((SECONDS + 8))
          while ((SECONDS < deadline)); do
            pgrep -s "$runner" >/dev/null || return "$status"
            sleep 0.2
          done
          pkill -KILL -s "$runner" || true
          return "$status"
        }

        # Prints: name, directory, label
        list_hidden() {
          shpool list --json |
            jq -r '.sessions[] | select(.status == "Disconnected")
              | [.name, (.started_at_unix_ms / 1000 | strflocaltime("%d/%m %H:%M"))] | @tsv' |
            while IFS=$'\t' read -r name started; do
              dir="$HOME"
              label="$name"
              if [[ -f "$records/$name" ]]; then
                dir="$(<"$records/$name")"
                label="''${name%%-*}  ''${dir/#"$HOME"/\~}"
              fi
              printf '%s\t%s\t%s  (started %s)\n' "$name" "$dir" "$label" "$started"
            done
        }

        if [[ $# == 2 && "$1" == stop ]]; then
          stop_agent "''${2##*/}"
          exit
        fi

        (($# == 1)) || usage
        case "$1" in
          list)
            list_hidden
            exit
            ;;
          claude | pi)
            name="$1-$(uuidgen)"
            mkdir -p "$records"
            printf '%s\n' "$PWD" >"$records/$name"
            ;;
          "" | -* | */*) usage ;;
          *) name="$1" ;;
        esac
        record="$records/$name"

        command=()
        if is_running "$name"; then
          # The agent enables extended keys and bracketed paste once, at startup, and
          # shpool does not replay them: without this, Shift+Enter and pasted
          # newlines submit the prompt after a reattach (shell-pool/shpool#44).
          printf '\e[>7u\e[?2004h'
        else
          if [[ ! -f "$record" ]]; then
            # It quit after the last save: the window comes back as a plain shell
            unlink_window
            exit 0
          fi
          if ! cd "$(<"$record")"; then
            unlink_window
            rm -f "$record"
            exit 1
          fi

          agent="''${name%%-*}"
          id="''${name#*-}"
          option="--session-id"
          # Claude Code refuses to create a conversation that already exists
          if [[ "$agent" == claude ]] && compgen -G "$HOME/.claude/projects/*/$id.jsonl" >/dev/null; then
            option="--resume"
          fi
          # shpool starts from an empty environment: zsh restores the session
          # variables through zshenv.
          printf -v run '%q ' ${lib.getExe agentRunner} "$record" "$agent" "$option" "$id"
          command=(--cmd "${lib.getExe pkgs.zsh} -c \"exec $run\"")
        fi

        link_window "$name"
        status=0
        shpool attach --force --dir . "''${command[@]}" -- "$name" || status=$?

        # After a detach, the agent is not there to reset the terminal
        printf '\e[<u\e[?2004l'

        # The agent quit, or another window took it. Otherwise shpool itself stopped:
        # the window keeps its link, so that the agent comes back with the session.
        if [[ ! -f "$record" ]] || is_running "$name"; then
          unlink_window
        fi
        exit "$status"
      '';
    };
  in {
    home.packages = [agentSession];

    # A bare `claude` or `pi` typed in Kitty starts an agent that outlives its window
    programs.zsh.initContent = ''
      _persistent_agent() {
        if (($# == 1)) && [[ $TERM == xterm-kitty && -t 0 && -t 1 && -z $SHPOOL_SESSION_NAME && -z $SSH_CONNECTION ]]; then
          agent-session "$1"
        else
          command "$@"
        fi
      }
      claude() { _persistent_agent claude "$@" }
      pi() { _persistent_agent pi "$@" }
    '';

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
