#!/usr/bin/env bash
# Local tmux plugin: tmux-sessions (TPM-compatible entrypoint).
set -euo pipefail

CURRENT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

get_tmux_option() {
  local option=$1
  local default_value=$2
  local value
  value=$(tmux show-option -gqv "$option")
  if [[ -n "$value" ]]; then
    printf '%s' "$value"
  else
    printf '%s' "$default_value"
  fi
}

key=$(get_tmux_option "@tmux-sessions-key" "Space")

if command -v tmux-sessions >/dev/null 2>&1; then
  cmd="tmux-sessions"
else
  cmd="bash '${CURRENT_DIR}/scripts/tmux-sessions.sh'"
fi

tmux bind-key "$key" run-shell "$cmd"
