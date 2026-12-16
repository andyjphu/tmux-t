# Shell snippet for `t`. Source from ~/.zshrc and/or ~/.bashrc.
alias t=~/.local/bin/t   # tmux session picker (or put `t` on PATH)

# Inside tmux, `exit` detaches instead of ending the shell, so the session is kept
# and the `t` picker comes back. Real exit: `builtin exit` or Ctrl+d.
exit() {
  if [ -n "$TMUX" ]; then echo "detached; session kept (real exit: builtin exit)"; tmux detach-client
  else builtin exit "$@"; fi
}
