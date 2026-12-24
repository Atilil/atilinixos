# Custom kitty tab bar:
#   - a non-interactive "pill" before the first tab showing the current session name
#   - each tab titled with the foreground process of its top-left window
#     (falls back to the active window), rendered with the stock powerline style
#   - the ticket and state of each pi agent in the tab, on an orange background
#     when one waits for the user
import json
import os
import tempfile
from pathlib import Path
from typing import Any

from kitty.boss import get_boss
from kitty.fast_data_types import Screen, add_timer, get_options, remove_timer
from kitty.tab_bar import (
    DrawData,
    ExtraData,
    TabBarData,
    as_rgb,
    draw_tab_with_powerline,
)

# Theme palette index used for the session pill
SESSION_COLOR_INDEX = 5
SESSION_ICON = "\uf07c"  # nf-fa-folder_open

# Raw exe names (after wrapper cleanup) mapped to a friendlier label.
# Shells are collapsed to "terminal" so short-lived commands don't flicker the title.
ALIASES = {
    "vim": "nvim",
    "zsh": "terminal",
    "bash": "terminal",
    "sh": "terminal",
}

# Nerd Font icon per label; anything not listed gets DEFAULT_ICON
ICONS = {
    "nvim": "\uf36f",  # nf-linux-neovim
    "terminal": "\ue795",  # nf-dev-terminal
    "lazygit": "\ue702",  # nf-dev-git
    "yazi": "\uf07c",  # nf-fa-folder_open
    "git": "\ue702",
    "claude": "\U000f06a9",  # nf-md-robot
    "pi": "\U000f03ff",  # nf-md-pi
    "htop": "\uf0e4",  # nf-fa-tachometer
    "btop": "\uf0e4",
    "ssh": "\uf233",  # nf-fa-server
    "python3": "\ue73c",  # nf-dev-python
    "python": "\ue73c",
    "docker": "\uf308",  # nf-linux-docker
    "man": "\uf02d",  # nf-fa-book
}
DEFAULT_ICON = "\uf013"  # nf-fa-cog

# One JSON file per pi process, written by users/yoann/pi/extensions/ticket-tracker.ts
AGENT_REGISTRY = (
    Path(os.environ.get("XDG_RUNTIME_DIR", tempfile.gettempdir()))
    / "pi-ticket-sessions"
)
AGENT_REFRESH_SECONDS = 1.0

# Glyph and color per state, most urgent first: the least urgent agents are
# hidden when a tab has more than MAX_AGENTS
AGENT_STATES = {
    "blocked": ("?", 0xFF0000),
    "question": ("?", 0xFF8700),
    "error": ("\u2715", 0xFF0000),
    "working": ("\u25cf", 0xFFD700),
    "waiting": ("\u25f7", 0x5FAFFF),
    "done": ("\u25cf", 0x00D700),
    "idle": ("\u25cb", 0x808080),
}
MAX_AGENTS = 3
ATTENTION_STATES = {"blocked", "question", "error"}
ATTENTION_BG = 0xFF8700
ATTENTION_FG = 0x000000

# Registry file name -> its content
Agents = dict[str, dict[str, Any]]


def _clean_exe(exe: str) -> str:
    name = os.path.basename(exe).lstrip(".")
    if name.endswith("-wrapped"):
        name = name[: -len("-wrapped")]
    return ALIASES.get(name, name)


def _launched_exe(cmdline: list[str]) -> str | None:
    """Strip session wrappers: `kitten run-shell direnv exec . vim` -> `vim`."""
    args = list(cmdline)
    while args:
        name = os.path.basename(args[0])
        if name == "kitten" and args[1:2] == ["run-shell"]:
            args = [a for a in args[2:] if not a.startswith("-")]
        elif name == "direnv" and args[1:2] == ["exec"]:
            args = args[3:]
        elif name == "agent-session":
            # `agent-session pi` or `agent-session pi-<id>`
            return args[1].partition("-")[0] if args[1:] else None
        else:
            return args[0]
    return None


def _process_name(tab_id: int) -> str | None:
    tab = get_boss().tab_for_id(tab_id)
    if tab is None:
        return None
    windows = [
        g.windows[-1]
        for g in tab.windows.iter_all_layoutable_groups(only_visible=True)
        if g.windows
    ]
    if windows:
        window = min(
            windows,
            key=lambda w: (
                w.geometry.top - w.geometry.spaces.top,
                w.geometry.left - w.geometry.spaces.left,
            ),
        )
    else:
        window = tab.active_window
    if window is None:
        return None
    if agent := window.user_vars.get("AGENT_SESSION"):
        return agent.partition("-")[0]
    # Oldest PID: the highest one is a child (e.g. claude's MCP servers), not the program.
    # Launch argv as fallback: the first draw happens before the program has started.
    procs = window.child.foreground_processes
    cmdline = min(procs, key=lambda p: p["pid"])["cmdline"] if procs else window.child.argv
    exe = _launched_exe(cmdline) or window.get_exe_of_child(oldest=True)
    return _clean_exe(exe)


def _known_agents() -> Agents:
    # After a config reload, kitty still draws with the previous run of this file
    # while the new run owns the timer. The boss is what both runs share.
    return getattr(get_boss(), "pi_agents", {})


def _read_agents() -> Agents:
    known = _known_agents()
    agents = {}
    for path in AGENT_REGISTRY.glob("*.json"):
        # A killed pi leaves its file behind
        if not os.path.exists(f"/proc/{path.stem}"):
            continue
        try:
            agents[path.name] = json.loads(path.read_text())
        except OSError:
            continue
        except ValueError:
            # Caught while pi rewrites it: keep the last known state
            if path.name in known:
                agents[path.name] = known[path.name]
    return agents


def _refresh_agents(_timer_id: int | None = None) -> None:
    boss = get_boss()
    agents = _read_agents()
    if agents != _known_agents():
        boss.pi_agents = agents
        for tab_manager in boss.all_tab_managers:
            tab_manager.mark_tab_bar_dirty()


def _start_refresh() -> None:
    boss = get_boss()
    boss.pi_agents = _read_agents()
    # Kitty runs this file again on a config reload: replace the previous timer
    if (previous := getattr(boss, "agent_refresh_timer", None)) is not None:
        remove_timer(previous)
    boss.agent_refresh_timer = add_timer(_refresh_agents, AGENT_REFRESH_SECONDS, True)


def _tab_agents(tab_id: int) -> list[dict[str, Any]]:
    """Status of the pi agents of the tab, in the order of its windows."""
    tab = get_boss().tab_for_id(tab_id)
    if tab is None:
        return []
    by_name = {
        a["agent"]: a
        for a in _known_agents().values()
        if a.get("agent") and a.get("state") in AGENT_STATES
    }
    names = [w.user_vars.get("AGENT_SESSION") for w in tab]
    return [by_name[name] for name in names if name in by_name]


def _highlight(tab: TabBarData, agents: list[dict[str, Any]]) -> TabBarData:
    # The active tab keeps its colors, otherwise nothing would tell it apart
    if tab.is_active or not any(a["state"] in ATTENTION_STATES for a in agents):
        return tab
    return tab._replace(inactive_bg=ATTENTION_BG, inactive_fg=ATTENTION_FG)


def _agents_label(
    draw_data: DrawData, tab: TabBarData, agents: list[dict[str, Any]]
) -> str:
    urgency = list(AGENT_STATES)
    by_urgency = sorted(
        range(len(agents)), key=lambda i: urgency.index(agents[i]["state"])
    )
    label = ""
    for i in sorted(by_urgency[:MAX_AGENTS]):
        glyph, color = AGENT_STATES[agents[i]["state"]]
        if ticket := agents[i].get("ticket"):
            label += f" #{ticket}"
        # The state colors are unreadable on the orange background
        if tab.is_active or tab.inactive_bg != ATTENTION_BG:
            glyph = f"{_sgr(color)}{glyph}{_sgr(draw_data.tab_fg(tab))}"
        label += f" {glyph}"
    hidden = len(agents) - MAX_AGENTS
    return f"{label} +{hidden}" if hidden > 0 else label


def _sgr(color: int) -> str:
    return f"\x1b[38;2;{color >> 16 & 255};{color >> 8 & 255};{color & 255}m"


def _draw_session_pill(draw_data: DrawData, screen: Screen, name: str) -> None:
    saved_fg, saved_bg = screen.cursor.fg, screen.cursor.bg
    pill_bg = as_rgb(get_options().color_table[SESSION_COLOR_INDEX])
    default_bg = as_rgb(int(draw_data.default_bg))

    screen.cursor.bg = pill_bg
    screen.cursor.fg = default_bg
    screen.cursor.bold = True
    screen.draw(f" {SESSION_ICON} {name} ")
    screen.cursor.bold = False
    screen.cursor.fg = pill_bg
    screen.cursor.bg = saved_bg
    screen.draw("\ue0b4")

    screen.cursor.fg, screen.cursor.bg = saved_fg, saved_bg
    screen.draw(" ")


def draw_tab(
    draw_data: DrawData,
    screen: Screen,
    tab: TabBarData,
    before: int,
    max_tab_length: int,
    index: int,
    is_last: bool,
    extra_data: ExtraData,
) -> int:
    if tab.tab_id >= 0:
        agents = _tab_agents(tab.tab_id)
        tab = _highlight(tab, agents)
        screen.cursor.bg = as_rgb(draw_data.tab_bg(tab))
        screen.cursor.fg = as_rgb(draw_data.tab_fg(tab))

        name = _process_name(tab.tab_id)
        title = f"{ICONS.get(name, DEFAULT_ICON)} {name}" if name else tab.title
        title += _agents_label(draw_data, tab, agents)
        tab = tab._replace(title=title)

    if index == 1 and screen.cursor.x == 0:
        session = tab.session_name or tab.active_session_name
        if session:
            _draw_session_pill(draw_data, screen, session)

    # The separator is drawn in the background color of the next tab
    if (following := extra_data.next_tab) and following.tab_id >= 0:
        extra_data.next_tab = _highlight(following, _tab_agents(following.tab_id))

    return draw_tab_with_powerline(
        draw_data, screen, tab, before, max_tab_length, index, is_last, extra_data
    )


_start_refresh()
