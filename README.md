# t: tmux session picker

`t` is a small full-screen picker for tmux sessions (Python 3 + curses, no dependencies).

| Key | On a session | On `+ new:` |
|---|---|---|
| → | enter the session | create it and enter |
| Enter | rename inline (Enter saves, Esc cancels) | create it, stay in picker |
| ↑ / ↓ | move | move |
| Esc | quit | quit |

On the `+ new:` row you just type the name; moving away keeps it (greyed). Sessions are
listed as `session:<Claude Code title>` when Claude Code runs in their active pane, matching
the terminal tab title set by `tmux.conf` below. After you detach, the picker comes back.

The list refreshes every second (about 3 ms per refresh), so it doubles as a monitor: each
row shows window count, attached state and last activity (`now`, `5m ago`, ...).

## Install

```sh
git clone https://github.com/andyjphu/tmux-t ~/projects/tmux-t
ln -sf ~/projects/tmux-t/t ~/.local/bin/t
cat ~/projects/tmux-t/tmux.conf >> ~/.tmux.conf && tmux source-file ~/.tmux.conf
echo 'source ~/projects/tmux-t/shell.sh' >> ~/.zshrc   # and/or ~/.bashrc
```

Test (isolated tmux server, needs tmux): `./test.sh`

## Overridden behavior (rollback guide)

Everything this setup changes from defaults, and how to undo it.

| What | Changed to | Undo |
|---|---|---|
| `exit` inside tmux (`shell.sh`) | detaches; session kept | remove the `exit()` function, or use `builtin exit` / Ctrl+d |
| `t` command (`shell.sh`) | alias to the picker | remove the alias |
| tmux `mouse` (`tmux.conf`) | `off`, so the terminal does selection | delete the line, or `tmux set -g mouse on` |
| tmux `status-left` | shows red `PREFIX` while Ctrl+b is armed | delete the line |
| tmux `set-titles` / `set-titles-string` | outer terminal title = `session[:claude title]` | delete both lines |
| tmux `default-shell` (optional) | zsh | delete the line |

Related VS Code settings this was used with (not applied by this repo):

| Setting | Value | Why |
|---|---|---|
| `terminal.integrated.tabs.title` (user) | `${sequence}` | tab shows the title tmux sends |
| `terminal.integrated.sendKeybindingsToShell` (user) | `false` | let VS Code keybindings (e.g. Cmd+V) work in the terminal |
| `terminal.integrated.defaultProfile.linux` (remote machine) | `zsh` | new remote terminals start zsh |

Remove a setting to restore VS Code's default.

## License

MIT
