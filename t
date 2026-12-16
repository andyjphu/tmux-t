#!/usr/bin/env python3
"""t: tmux session picker.
  Up/Down move      → enter session (on "+ new": create and enter)
  Enter rename inline (on "+ new": create)      Esc quit
After you detach (or type `exit` inside tmux) the picker comes back."""
import curses, os, subprocess, time

LABEL = "#S#{?#{m:*claude*,#{pane_current_command}},:#{pane_title},}"  # same as VS Code tab
REFRESH_MS = 1000  # live refresh: ~3 ms per tmux call, negligible
BAD = set(":. ")  # tmux forbids ':' and '.'; no spaces keeps names easy to type

def tmux(*a):
    return subprocess.run(["tmux", *a], capture_output=True, text=True)

def sessions():
    """[name, label, windows, attached, last_activity_epoch] per session."""
    r = tmux("ls", "-F", "\t".join(["#{session_name}", LABEL, "#{session_windows}",
                                    "#{session_attached}", "#{session_activity}"]))
    return [l.split("\t") for l in r.stdout.splitlines()] if r.returncode == 0 else []

def ago(epoch):
    s = max(0, int(time.time()) - int(epoch or 0))
    for unit, n in (("d", 86400), ("h", 3600), ("m", 60)):
        if s >= n:
            return f"{s // n}{unit} ago"
    return "now" if s < 5 else f"{s}s ago"

def ui(scr, start):
    curses.use_default_colors()
    curses.init_pair(1, 8 if curses.COLORS > 8 else curses.COLOR_WHITE, -1)
    grey = curses.color_pair(1) | (curses.A_DIM if curses.COLORS <= 8 else 0)
    rows = sessions()
    sel = next((i for i, r in enumerate(rows) if r[0] == start), 0)
    scr.timeout(REFRESH_MS)
    new_name, edit, msg = "", None, ""  # edit = text buffer while renaming rows[sel]
    while True:
        new = len(rows)
        sel = min(sel, new)
        scr.erase()
        W = scr.getmaxyx()[1] - 1
        scr.addstr(0, 0, "tmux sessions  ↑↓ move · → enter · Enter rename · Esc quit"[:W], grey)
        cur = None
        for i, (name, label, w, a, act) in enumerate(rows):
            hi = curses.A_REVERSE if i == sel else 0
            y = i + 2
            if i == sel and edit is not None:
                scr.addstr(y, 0, "  rename: ", hi)
                scr.addstr(edit, hi)
                cur = (y, 10 + len(edit))
                scr.addstr(" " * max(0, W - scr.getyx()[1]), hi)
                continue
            info = f"  ({w} win{'s' if w != '1' else ''}{', attached' if a != '0' else ''}) · {ago(act)}"
            scr.addstr(y, 0, ("  " + label)[:W], hi)
            scr.addstr(info[:max(0, W - scr.getyx()[1])], hi | grey)
            scr.addstr(" " * max(0, W - scr.getyx()[1]), hi)
        y, on = new + 2, sel == new
        hi = curses.A_REVERSE if on else 0
        scr.addstr(y, 0, "  + new: ", hi)
        if not new_name:
            scr.addstr(" ", hi)
        scr.addstr(new_name or "type a name", hi if new_name and on else grey | hi)
        scr.addstr(" " * max(0, W - scr.getyx()[1]), hi)
        if on:
            cur = (y, 9 + len(new_name))
        if msg:
            scr.addstr(y + 2, 0, msg[:W], grey)
        if cur:
            curses.curs_set(1); scr.move(*cur)
        else:
            curses.curs_set(0)

        try:
            k = scr.get_wch()
        except curses.error:  # timeout: refresh, keep selection by name
            picked = rows[sel][0] if sel < len(rows) else None
            if edit is None:
                rows = sessions()
                sel = next((i for i, r in enumerate(rows) if r[0] == picked), len(rows) if picked is None else min(sel, len(rows)))
            continue
        msg = ""
        typing = edit is not None or on
        if k == curses.KEY_RESIZE:
            continue
        if edit is not None:  # ---- inline rename mode
            if k in ("\n", "\r", curses.KEY_ENTER):
                old, target = rows[sel][0], rows[sel][0]
                if edit and edit != old:
                    r = tmux("rename-session", "-t", "=" + old, edit)
                    msg = r.stderr.strip() or f"renamed {old} → {edit}"
                    target = old if r.returncode else edit
                rows, edit = sessions(), None
                sel = next((i for i, r in enumerate(rows) if r[0] == target), sel)
            elif k in ("\x1b",):
                edit = None
            elif k in (curses.KEY_BACKSPACE, "\x7f", "\b"):
                edit = edit[:-1]
            elif isinstance(k, str) and k.isprintable() and k not in BAD:
                edit += k
            continue
        if k == curses.KEY_UP:
            sel = max(0, sel - 1)
        elif k == curses.KEY_DOWN:
            sel = min(new, sel + 1)
        elif k in ("\x1b", "\x03"):
            return None
        elif k == curses.KEY_RIGHT:
            if not on:
                return rows[sel][0]
            if new_name:
                if new_name not in [r[0] for r in rows]:
                    tmux("new-session", "-d", "-s", new_name)
                return new_name
        elif k in ("\n", "\r", curses.KEY_ENTER):
            if not on:
                edit = rows[sel][0]
            elif new_name:
                r = tmux("new-session", "-d", "-s", new_name)
                msg = r.stderr.strip() or f"created {new_name} (→ to enter)"
                rows = sessions()
                sel = next((i for i, r in enumerate(rows) if r[0] == new_name), sel)
                new_name = "" if not r.stderr else new_name
        elif on and k in (curses.KEY_BACKSPACE, "\x7f", "\b"):
            new_name = new_name[:-1]
        elif on and isinstance(k, str) and k.isprintable() and k not in BAD:
            new_name += k

def main():
    os.environ.setdefault("ESCDELAY", "25")
    inside = bool(os.environ.get("TMUX"))
    last = None
    while True:
        try:
            name = curses.wrapper(ui, last)
        except KeyboardInterrupt:
            return
        if not name:
            return
        if inside:  # can't nest: switch this client and stop
            os.execvp("tmux", ["tmux", "switch-client", "-t", "=" + name])
        subprocess.run(["tmux", "attach", "-t", "=" + name])  # returns on detach
        last = name

if __name__ == "__main__":
    main()
