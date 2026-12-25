# Global watcher that saves the open project sessions, so that kitty-session-picker
# can bring back their tabs, splits and agents after kitty closes. Closing the last
# window of a session by hand deletes its save: it opens from its starting point again.
import json
import os
import re
import shlex
import time
from pathlib import Path

from kitty.boss import Boss
from kitty.config import atomic_save
from kitty.constants import config_dir, unserialize_launch_flag
from kitty.fast_data_types import (
    NO_CLOSE_REQUESTED,
    add_timer,
    current_application_quit_request,
)
from kitty.launch import parse_launch_args
from kitty.session import default_save_as_session_opts, session_launch_line
from kitty.utils import log_error, shlex_split

PROJECTS = Path(config_dir) / "sessions"
SAVED = Path.home() / ".local/state/kitty/sessions"

# Set by agent-session (aspects/ai/shpool.nix) on the window that shows an agent
AGENT_VAR = "AGENT_SESSION"
EDITORS = {"nvim", "vim"}
# Any other command comes back as an empty shell: rerunning `tofu apply` or `rm`
# because a window was restored would be dangerous.
RESTORABLE = EDITORS | {"lazygit", "yazi", "gh-dash"}
LAUNCHER = ["kitten", "run-shell", "direnv", "exec", "."]
PLAIN_COMMAND = re.compile(r"[\w./+=:,@ -]+")

SAVE_DELAY = 1.0
# The windows of a closing session disappear one after the other. Waiting for the
# last one avoids saving a session that is only half closed.
CLOSE_DELAY = 1.5

OWNER_LINE = f"# saved by {os.getpid()}-{time.time_ns()}"

_state = {"scheduled": False, "not_before": 0.0, "quitting": False}
_last_saved: dict[str, str] = {}
# Whether the last window that closed in each session was closed by hand
_closed_by_hand: dict[str, bool] = {}
_closed_as_a_whole: set[str] = set()

_close_windows_no_confirm = Boss.close_windows_no_confirm


def _close_session_windows(boss, windows):
    # Only close_session calls this method, and on_close cannot tell it from the rest
    _closed_as_a_whole.update(w.effective_session_name for w in windows)
    _close_windows_no_confirm(boss, windows)


Boss.close_windows_no_confirm = _close_session_windows


def _schedule(boss, delay=SAVE_DELAY):
    if _state["scheduled"] or _state["quitting"]:
        return
    _state["scheduled"] = True
    add_timer(lambda _: _on_timer(boss), delay, False)


def _on_timer(boss):
    _state["scheduled"] = False
    remaining = _state["not_before"] - time.monotonic()
    if remaining > 0:
        _schedule(boss, remaining)
    else:
        _save_all(boss)


def _project_windows(boss):
    projects = {}
    for tab in boss.all_tabs:
        for group in tab.windows.groups:
            if not group.windows:
                continue
            # The other windows of a group are overlays, such as the F7 and F8 pickers
            window = group.windows[0]
            name = window.effective_session_name
            if name and (PROJECTS / f"{name}.kitty-session").exists():
                projects.setdefault(name, set()).add(window)
    return projects


def _save_all(boss):
    if _state["quitting"]:
        return
    projects = _project_windows(boss)
    # A logout can kill the programs before kitty, as if they had quit by themselves
    is_ending = (
        boss.desktop_session_ending
        or current_application_quit_request() != NO_CLOSE_REQUESTED
    )
    for name in _last_saved.keys() - projects.keys():
        by_hand = _closed_by_hand.get(name) and name not in _closed_as_a_whole
        if by_hand and not is_ending:
            _delete(name)
        del _last_saved[name]
    _closed_as_a_whole.intersection_update(projects)
    _closed_by_hand.clear()
    for name, windows in projects.items():
        try:
            _save(boss, name, frozenset(windows))
        except (KeyError, OSError, ValueError) as err:
            log_error(f"Failed to save the session {name}: {err!r}")


def _is_owned(path):
    with path.open() as f:
        return f.readline().rstrip("\n") == OWNER_LINE


def _delete(name):
    path = SAVED / f"{name}.kitty-session"
    try:
        if _is_owned(path):
            path.unlink()
    except OSError as err:
        log_error(f"Failed to delete the saved session {name}: {err!r}")


def _save(boss, name, windows):
    path = SAVED / f"{name}.kitty-session"
    # The last kitty process that opened a session owns its file. Another process
    # that still shows it lost its agents to the new one and must not save that.
    if name in _last_saved and path.exists() and not _is_owned(path):
        return

    opts = default_save_as_session_opts()
    lines = []
    for tab_manager in boss.all_tab_managers:
        lines += tab_manager.serialize_state_as_session(
            str(path), windows, is_first=not lines, ser_opts=opts
        )
    if not lines:
        return
    lines = [
        _launch_line(boss, line) if line.startswith("launch ") else line
        for line in lines
    ]
    text = "\n".join([OWNER_LINE, *lines, ""])
    if text != _last_saved.get(name):
        SAVED.mkdir(parents=True, exist_ok=True)
        atomic_save(text.encode(), str(path))
        _last_saved[name] = text


def _launch_line(boss, line):
    _, serialized, *args = shlex_split(line, True)
    window_id = json.loads(serialized.removeprefix(unserialize_launch_flag))["id"]
    launched = parse_launch_args(args).args
    options = args[: len(args) - len(launched)]
    command = _command(boss.window_id_map[window_id], launched)
    if not EDITORS.intersection(command):
        # Left behind by nvim, it would disable ctrl+h/j/k/l in the restored shell
        options = [o for o in options if not o.startswith("--var=IS_NVIM=")]
    return session_launch_line(["launch", serialized, *options, *command])


def _command(window, launched):
    if agent := window.user_vars.get(AGENT_VAR):
        return ["kitten", "run-shell", "agent-session", agent]
    if window.at_prompt:
        return []
    if typed := window.last_cmd_cmdline:
        try:
            program, *args = shlex.split(typed)
        except ValueError:
            return []
        if program not in RESTORABLE:
            return []
        return [*LAUNCHER, program, *(args if PLAIN_COMMAND.fullmatch(typed) else [])]
    prefix, program = launched[: len(LAUNCHER)], launched[len(LAUNCHER) :]
    if prefix == LAUNCHER and program and program[0] in RESTORABLE:
        return launched
    return []


def _is_closed_by_hand(window, data):
    # The other reasons are the end of kitty or of an OS window
    if data["reason"] != "window":
        return False
    # agent-session exits with its variable still set when shpool itself stops
    return data["cause"] == "closed" or AGENT_VAR not in window.user_vars


def on_close(boss, window, data):
    _closed_by_hand[window.effective_session_name] = _is_closed_by_hand(window, data)
    _state["not_before"] = time.monotonic() + CLOSE_DELAY
    _schedule(boss)


def on_quit(boss, window, data):
    if data.get("confirmed"):
        _save_all(boss)
        # Programs stop one by one while kitty quits
        _state["quitting"] = True


def _on_change(boss, window, data):
    _schedule(boss)


on_resize = _on_change
on_set_user_var = _on_change
on_cwd_change = _on_change
on_cmd_startstop = _on_change
on_tab_bar_dirty = _on_change
