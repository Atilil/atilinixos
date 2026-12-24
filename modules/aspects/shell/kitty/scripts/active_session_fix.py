# Global watcher used only to patch kitty when it loads this file.
#
# `Boss.active_session` tests `if t := self.active_tab`, but a tab without windows is
# falsy because `Tab` defines `__len__`. While the last window of a tab closes, the
# session is thus empty, so `tab_bar_filter` rejects the other tabs of the session
# and kitty activates a tab outside of it.
from kitty.boss import Boss


def _active_session(boss: Boss) -> str:
    tab = boss.active_tab
    if tab is None:
        return ""
    window = tab.active_window
    return (
        tab.created_in_session_name if window is None else window.effective_session_name
    )


Boss.active_session = property(_active_session)
