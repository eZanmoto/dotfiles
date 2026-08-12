#!/usr/bin/env bash
#
# Split the current tmux window into a project layout. Run from a fresh window
# (one pane) inside the project directory.
#
# Layout (the horizontal dividers on each side are independent):
#
#     +------+----------+
#     | nvim | claude   |
#     +------+----------+
#     | bash | build sh |
#     +------+----------+
#
# The pane the script is launched from becomes the nvim pane.

set -euo pipefail

if [[ -z "${TMUX:-}" ]]; then
    echo "open_proj.sh: must be run from inside tmux" >&2
    exit 1
fi

pane_count=$(tmux display-message -p '#{window_panes}')
if [[ "$pane_count" -gt 1 ]]; then
    echo "open_proj.sh: window already has multiple panes; refusing to split" >&2
    exit 1
fi

path="$(pwd)"

if [[ -f scripts/with_build_env.sh ]]; then
    build_env_cmd='bash scripts/with_build_env.sh --dev bash'
else
    build_env_cmd='bash'
fi

orig_pane=$(tmux display-message -p '#{pane_id}')

# Main split: full-height vertical divider, right column for claude/build.
claude_pane=$(tmux split-window -h -P -F '#{pane_id}' -t "$orig_pane" -c "$path")

# Right column: build shell beneath claude.
build_pane=$(tmux split-window -v -P -F '#{pane_id}' -t "$claude_pane" -c "$path")
tmux send-keys -t "$claude_pane" 'claude' C-m
tmux send-keys -t "$build_pane" "$build_env_cmd" C-m

# Left column: bash beneath nvim, fixed at 10 lines. Done last so its split is
# independent of the right column's, leaving each side free to be resized on
# its own.
tmux split-window -v -l 10 -t "$orig_pane" -c "$path"

tmux select-pane -t "$orig_pane"

exec nvim
