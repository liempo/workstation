#!/usr/bin/env bash
# Local tmux plugin: tmux-ssh (TPM-compatible entrypoint).
# Keeps pane splits on the session's @ssh-host inside SSH sessions,
# and preserves the current local directory in local sessions.
set -euo pipefail

# Clear legacy bindings when reloading an existing server.
tmux unbind-key S 2>/dev/null || true
tmux unbind-key -T root F12 2>/dev/null || true
tmux unbind-key -T off F12 2>/dev/null || true

tmux bind-key % if-shell -F '#{@ssh-host}' \
  'run-shell "tmux split-window -h -t \"#{pane_id}\" ssh -t -- #{q:@ssh-host}"' \
  'split-window -h -c "#{pane_current_path}"'

tmux bind-key '"' if-shell -F '#{@ssh-host}' \
  'run-shell "tmux split-window -v -t \"#{pane_id}\" ssh -t -- #{q:@ssh-host}"' \
  'split-window -v -c "#{pane_current_path}"'
