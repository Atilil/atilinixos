# Closes a window, a tab or a session along with the agents it shows
# (aspects/ai/shpool.nix). Only these shortcuts can stop an agent: closing kitty, an OS
# window or a session with close_session never goes through here, so it always leaves
# the agents running.
#
# This file is both a kitten, for the shortcuts, and a global watcher, for the state
# that the agents report with OSC 7501.
from kittens.tui.handler import result_handler

AGENT_VAR = "AGENT_SESSION"
BUSY_STATES = {"working", "blocked"}


def on_program_status_change(boss, window, data):
    # Kitty drops `done` once the user has seen it, but the agent is still idle
    if records := data["program_status"]:
        window.agent_was_idle = _all_idle(records)


def on_set_user_var(boss, window, data):
    if data["key"] == AGENT_VAR:
        window.agent_was_idle = False


def _all_idle(records):
    return all(record["state"] not in BUSY_STATES for record in records)


def _is_idle(window):
    if records := window.program_status.as_list():
        return _all_idle(records)
    # Without any report, for example after a reattach, the state is unknown
    return getattr(window, "agent_was_idle", False)


def _empties_os_window(tab, closing):
    return all(w in closing for t in tab.tab_manager_ref() for w in t)


def _agents(windows):
    return {w.id: name for w in windows if (name := w.user_vars.get(AGENT_VAR))}


def _stop(boss, name):
    boss.run_background_process(["agent-session", "stop", name])


def _close_session(boss, window):
    session = window.effective_session_name
    if not session:
        boss.ring_bell_if_allowed()
        return

    def session_windows():
        return [w for w in boss.all_windows if w.effective_session_name == session]

    def on_confirm(confirmed):
        if not confirmed:
            return
        windows = session_windows()
        for name in _agents(windows).values():
            _stop(boss, name)
        # Unlike close_windows_no_confirm, this makes autosave.py delete the save, which
        # would bring back empty shells in place of the stopped agents
        for w in windows:
            boss.mark_window_for_close(w)

    agents = _agents(session_windows())
    busy = sum(not _is_idle(boss.window_id_map[id]) for id in agents)
    message = f"Close the session {session} and stop its agents ({len(agents)})?"
    if busy:
        message += f"\nWorking, or in an unknown state: {busy}."
    boss.confirm(message, on_confirm, window=window, title="Close session?")


def main(args):
    pass


@result_handler(no_ui=True)
def handle_result(args, answer, target_window_id, boss):
    window = boss.window_id_map.get(target_window_id)
    if window is None:
        return
    if args[1] == "session":
        _close_session(boss, window)
        return
    tab = window.tabref()
    is_tab = args[1] == "tab"
    closing = list(tab) if is_tab else [window]
    agents = _agents(closing)

    # Closing the last window closes kitty, which must not stop any agent
    if not agents or _empties_os_window(tab, closing):
        if is_tab:
            boss.close_tab(tab)
        else:
            boss.mark_window_for_close(window)
        return

    asked = {id for id in agents if not _is_idle(boss.window_id_map[id])}

    def close(stop_asked=False):
        for id, name in agents.items():
            agent = boss.window_id_map.get(id)
            # The agent may have quit or changed while the question was shown
            if agent is None or agent.user_vars.get(AGENT_VAR) != name:
                continue
            if stop_asked if id in asked else _is_idle(agent):
                _stop(boss, name)
        if is_tab and boss.tab_for_id(tab.id):
            boss.close_tab_no_confirm(tab)
        elif window.id in boss.window_id_map:
            boss.mark_window_for_close(window)

    def on_choice(choice):
        if choice in ("s", "b"):
            close(stop_asked=choice == "s")

    def on_confirm(confirmed):
        if confirmed:
            close()

    if asked:
        boss.choose(
            "An agent here is working, or its state is unknown.",
            on_choice,
            "b:Keep in background",
            "s;red:Stop",
            "c:Cancel",
            window=window,
            default="b",
            title="Close agent?",
        )
    elif len(closing) > 1:
        boss.confirm(
            "Close this tab and stop its idle agents?",
            on_confirm,
            window=window,
            title="Close tab?",
        )
    else:
        close()
