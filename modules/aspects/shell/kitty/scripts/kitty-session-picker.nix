_: {
  den.aspects.kitty.homeManager = {pkgs, ...}: let
    # fzf picker to open projects, SSH hosts (~/.ssh/config) and hidden agents.
    # A project opens as autosave.py last saved it. Its file in kitty/sessions is only
    # the starting point, which Ctrl+R opens again.
    # Replaces the native goto_session-on-directory picker.
    # Adapted from https://github.com/linkarzu/dotfiles-latest/blob/main/kitty/scripts/kitty-zoxide-session.sh
    kittySessionPicker = pkgs.writeShellApplication {
      name = "kitty-session-picker";
      runtimeInputs = [pkgs.fzf pkgs.jq];
      text = ''
        set -euo pipefail

        session_dir="/tmp/kitty-picker-sessions"
        project_dir="$HOME/.config/kitty/sessions"
        saved_dir="$HOME/.local/state/kitty/sessions"

        collect_ssh_config_files() {
          local root_config="$HOME/.ssh/config"
          [[ -f "$root_config" ]] || return 0
          local queue=("$root_config") processed="|" files=()
          while ((''${#queue[@]})); do
            local file="''${queue[0]}"
            queue=("''${queue[@]:1}")
            [[ "$processed" == *"|''${file}|"* ]] && continue
            processed+="''${file}|"
            [[ -f "$file" ]] || continue
            files+=("$file")
            while IFS= read -r line || [[ -n "$line" ]]; do
              line="''${line%%#*}"
              if [[ "$line" =~ ^[[:space:]]*Include[[:space:]]+(.+) ]]; then
                for pattern in ''${BASH_REMATCH[1]}; do
                  pattern="''${pattern/#\~/$HOME}"
                  for match in $pattern; do
                    [[ -f "$match" ]] && queue+=("$match")
                  done
                done
              fi
            done <"$file"
          done
          printf "%s\n" "''${files[@]}"
        }

        print_ssh_menu_lines() {
          local config_files=()
          while IFS= read -r f; do config_files+=("$f"); done < <(collect_ssh_config_files)
          ((''${#config_files[@]})) || return 0
          # Hosts are buffered per block and dropped when the block sets
          # `User git`: those are git forges (gitlab, forgejo), not shells.
          awk '
            function flush(  i) {
              if (!is_git) for (i = 1; i <= n; i++) print hosts[i]
              n = 0; is_git = 0
            }
            FNR == 1 { flush() }
            { sub(/[ \t]*#.*/, "")
              key = tolower($1)
              if (key == "host" || key == "match") {
                flush()
                if (key == "match") next
                for (i = 2; i <= NF; i++) {
                  h = $i
                  if (h ~ /^[!]/) continue
                  if (h ~ /[\\*?]/) continue
                  hosts[++n] = h
                }
              } else if (key == "user" && $2 == "git") {
                is_git = 1
              }
            }
            END { flush() }
          ' "''${config_files[@]}" | sort -u | while IFS= read -r host; do
            [[ -z "$host" ]] && continue
            printf "ssh:%s\tssh-%s\n" "$host" "$host"
          done
        }

        print_project_lines() {
          shopt -s nullglob
          for f in "$project_dir"/*.kitty-session; do
            name="$(basename "$f" .kitty-session)"
            printf "sess:%s\t%s\n" "$name" "$name"
          done
          shopt -u nullglob
        }

        # agent-session comes from the `ai` bundle, which not every user has
        print_hidden_agent_lines() {
          command -v agent-session >/dev/null || return 0
          agent-session list | while IFS=$'\t' read -r name dir label; do
            printf "agent:%s:%s\tagent: %s\n" "$name" "$dir" "$label"
          done
        }

        print_menu_lines() {
          print_project_lines
          print_hidden_agent_lines || true
          print_ssh_menu_lines
        }

        is_open() {
          kitty @ ls | jq -e --arg name "$1" 'any(.[].tabs[].windows[]; .session_name == $name)' >/dev/null
        }

        open_project() {
          local file="$saved_dir/$1.kitty-session"
          [[ -f "$file" ]] || file="$project_dir/$1.kitty-session"
          kitty @ action goto_session "$file"
        }

        reset_project() {
          if is_open "$1"; then
            read -rsn1 -p "$1 is open: close it first (F7, Esc, d). Press any key." || true
            return
          fi
          kitty @ action goto_session "$project_dir/$1.kitty-session"
        }

        open_agent() {
          kitty @ launch --type=tab --add-to-session=. --cwd="$2" \
            kitten run-shell agent-session "$1" >/dev/null
        }

        focus_or_launch_ssh() {
          local host="$1" safe_host session_file
          safe_host="$(printf "%s" "$host" | tr -cs 'A-Za-z0-9._-' '_')"
          mkdir -p "$session_dir"
          session_file="''${session_dir}/ssh-''${safe_host}.kitty-session"
          cat >"$session_file" <<EOF
        layout tall
        launch --title "ssh-''${host}" kitten ssh ''${host}
        focus
        focus_os_window
        EOF
          kitty @ action goto_session "$session_file"
        }

        menu_lines="$(print_menu_lines)"
        if [[ -z "''${menu_lines:-}" ]]; then
          echo "Nothing to show (no projects, agents or SSH hosts)."
          exit 1
        fi

        set +e
        fzf_out="$(
          printf "%s\n" "$menu_lines" |
            fzf --exact --ansi --height=100% --reverse \
              --header="Type to filter, enter open, ctrl-r open from the starting point, esc quit" \
              --prompt="Kitty sessions > " \
              --no-multi \
              --with-nth=2.. \
              --expect=enter,esc,ctrl-r \
              --bind 'enter:accept' \
              --bind 'esc:abort'
        )"
        fzf_rc=$?
        set -e

        if [[ $fzf_rc -ne 0 && -z "''${fzf_out:-}" ]]; then
          exit 0
        fi
        key="$(printf "%s\n" "$fzf_out" | head -n1)"
        if [[ "$key" == "esc" ]]; then
          exit 0
        fi
        sel="$(printf "%s\n" "$fzf_out" | sed -n '2p' || true)"
        selected=""
        if [[ -n "''${sel:-}" ]]; then
          selected="$(printf "%s" "$sel" | awk -F'\t' '{print $1}')"
        fi
        if [[ -z "''${selected:-}" ]]; then
          exit 0
        fi

        case "$selected" in
          ssh:*) focus_or_launch_ssh "''${selected#ssh:}" ;;
          sess:*)
            if [[ "$key" == "ctrl-r" ]]; then
              reset_project "''${selected#sess:}"
            else
              open_project "''${selected#sess:}"
            fi
            ;;
          agent:*)
            selected="''${selected#agent:}"
            open_agent "''${selected%%:*}" "''${selected#*:}"
            ;;
        esac
      '';
    };
  in {
    programs.kitty.keybindings."f8" = "launch --type=overlay ${kittySessionPicker}/bin/kitty-session-picker";
  };
}
