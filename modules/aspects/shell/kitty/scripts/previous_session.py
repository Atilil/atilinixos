# Global watcher that returns to the most recently used session when the last window
# of the active session closes.
#
# Kitty closes the tabs of a session one by one and can empty its tab history before
# the last one, in which case it falls back to the first tab of the OS window.
from kitty.session import append_to_session_history, goto_session_history


def on_close(boss, window, data):
    tab = window.tabref()
    tab_manager = tab.tab_manager_ref() if tab else None
    name = window.effective_session_name
    if boss.is_quitting or not name or tab_manager is None:
        return
    if tab_manager.active_tab is not tab or any(w is not window for w in tab):
        return
    others = [w for t in tab_manager for w in t if w is not window]
    if any(w.effective_session_name == name for w in others):
        return

    # `goto_session -1` does nothing when it lands on a closed session
    if name in goto_session_history:
        goto_session_history.remove(name)
    candidates = [w for w in others if w.effective_session_name]
    if candidates:
        previous = max(candidates, key=lambda w: w.last_focused_at)
        append_to_session_history(previous.effective_session_name)
        boss.set_active_window(previous)
