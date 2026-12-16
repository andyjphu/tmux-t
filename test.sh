#!/usr/bin/env bash
# Drives `t` in an isolated tmux server (your sessions are untouched). Run: ./test.sh
set -euo pipefail
T="$(cd "$(dirname "$0")" && pwd)/t"
export TMUX_TMPDIR="$(mktemp -d)"; unset TMUX
H="tmux -L t-harness"
trap '$H kill-server 2>/dev/null; tmux kill-server 2>/dev/null; rm -rf "$TMUX_TMPDIR"' EXIT
tmux new -d -s alpha; tmux new -d -s beta
$H new -d -s h -x 70 -y 12 "env -u TMUX TMUX_TMPDIR=$TMUX_TMPDIR TERM=xterm-256color $T; echo PICKER-EXITED; sleep 30"
# wait_for TEXT: poll the picker pane up to 10 s for TEXT
wait_for() { for _ in $(seq 50); do $H capture-pane -p -t h | grep -qF "$1" && return 0; sleep 0.2; done; return 1; }
wait_for "alpha" || { echo "FAIL: list"; exit 1; }
# live refresh: a session created outside the picker appears, with its Claude label
cp /bin/sh "$TMUX_TMPDIR/claude"   # a process named "claude" (scripts show as "sh")
tmux new -d -s zeta "$TMUX_TMPDIR/claude" -c 'printf "\033]2;Fake task\033\\\\"; while :; do sleep 1; done'
wait_for "zeta:Fake task" || { echo "FAIL: live refresh / claude label"; exit 1; }
wait_for "now" || { echo "FAIL: last-active time"; exit 1; }
$H send -t h Enter; $H send -t h BSpace BSpace BSpace BSpace BSpace; $H send -t h -l gamma; $H send -t h Enter
wait_for "renamed alpha → gamma" || { echo "FAIL: rename"; exit 1; }
$H send -t h Right; sleep 2
[ "$(tmux ls -F '#S #{session_attached}' | grep gamma)" = "gamma 1" ] || { echo "FAIL: enter"; exit 1; }
$H send -t h -l "tmux detach-client"; $H send -t h Enter
wait_for "tmux sessions" || { echo "FAIL: picker returns after detach"; exit 1; }
$H send -t h Left; sleep 0.5; wait_for "tmux sessions" || { echo "FAIL: ← must not quit"; exit 1; }
$H send -t h Escape
wait_for "PICKER-EXITED" || { echo "FAIL: quit"; exit 1; }
echo "all checks pass"
