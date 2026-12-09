# Packaged by home/shell.nix as tmux-sessions (Bash).
# Session picker TUI powered by sesh + fzf --tmux with SSH session support.
# Lists active tmux sessions by default; switches to sessions + zoxide as you type.

set -euo pipefail

get_tmux_option() {
  local option=$1
  local default_value=$2
  local value
  value=$(tmux show-option -gqv "$option" 2>/dev/null || true)
  if [[ -n "$value" ]]; then
    printf '%s' "$value"
  else
    printf '%s' "$default_value"
  fi
}

badge_ssh_sessions() {
  # Give active ssh/<host> sessions a yellow SSH badge while keeping sesh's formatting for others.
  awk '
    {
      if ($0 ~ / ssh\//) {
        sub(/^[^ ]+ /, "\033[33m󰣀\033[39m ")
      }
      print
    }
  '
}

list_tmux_sessions() {
  sesh list -i -t | badge_ssh_sessions | awk '{ printf "%s\ttmux\n", $0 }'
}

list_zoxide_dirs() {
  sesh list -i -z | awk '{ printf "%s\tzoxide\n", $0 }'
}

list_all_sessions() {
  local active_sessions
  active_sessions=$(tmux list-sessions -F '#{session_name}' 2>/dev/null || true)
  sesh list -i -t -z -d | badge_ssh_sessions | awk -v active="$active_sessions" '
    BEGIN {
      n = split(active, a, "\n")
      for (i = 1; i <= n; i++) if (a[i] != "") is_tmux[a[i]] = 1
    }
    {
      clean = $0
      gsub(/\033\[[0-9;]*m/, "", clean)
      sub(/^[^ ]+ /, "", clean)
      kind = (clean in is_tmux) ? "tmux" : "zoxide"
      printf "%s\t%s\n", $0, kind
    }
  '
}

list_ssh_hosts() {
  local zsh_hist="${SSH_HISTORY_FILE:-$HOME/.zsh_history}"
  local bash_hist="${SSH_BASH_HISTORY_FILE:-$HOME/.bash_history}"
  local config="${SSH_CONFIG:-$HOME/.ssh/config}"
  local known_hosts="${SSH_KNOWN_HOSTS:-$HOME/.ssh/known_hosts}"
  local ignored_file="${SSH_IGNORED_HOSTS_FILE:-${XDG_STATE_HOME:-$HOME/.local/state}/tmux-sessions/ignored-ssh-hosts}"
  awk '
    BEGIN {
      IGNORECASE = 1
      # SSH flags that consume the following argument.
      split("b c D E e F I i J L l m O o p Q R S W w", tmp, " ")
      for (k in tmp) arg_flag["-" tmp[k]] = 1
    }
    src == "history" {
      line = $0
      sub(/^: [0-9]+:[0-9]+;/, "", line)
      if (line !~ /^[[:space:]]*ssh[[:space:]]+/) next
      n = split(line, tok, /[[:space:]]+/)
      skip = 0
      dest = ""
      for (i = 2; i <= n; i++) {
        t = tok[i]
        if (skip) { skip = 0; continue }
        if (t == "--") {
          if (i + 1 <= n) dest = tok[i + 1]
          break
        }
        if (t in arg_flag) { skip = 1; continue }
        if (t ~ /^-/) continue
        dest = t
        break
      }
      if (dest ~ /^[[:alnum:]_][[:alnum:]_.:@%-]*$/) {
        hist[++hist_n] = dest
      }
      next
    }
    src == "config" {
      if (!hist_flushed) {
        for (i = hist_n; i >= 1; i--) {
          if (!seen[hist[i]]++) {
            printf "\033[33m󰣀\033[39m ssh %s\tssh-history\n", hist[i]
          }
        }
        hist_flushed = 1
      }
      if (/^[[:space:]]*Host[[:space:]]+/) {
        for (i = 2; i <= NF; i++) {
          if ($i ~ /^#/) break
          if ($i !~ /[*?!]/ && !seen[$i]++) {
            printf "\033[33m󰣀\033[39m ssh %s\tssh-config\n", $i
          }
        }
      }
      next
    }
    src == "known_hosts" {
      if (!hist_flushed) {
        for (i = hist_n; i >= 1; i--) {
          if (!seen[hist[i]]++) {
            printf "\033[33m󰣀\033[39m ssh %s\tssh-history\n", hist[i]
          }
        }
        hist_flushed = 1
      }
      if (/^[[:space:]]*(#|@|\||$)/) next
      n = split($1, hosts, ",")
      for (i = 1; i <= n; i++) {
        h = hosts[i]
        gsub(/^\[|\](:[0-9]+)?$/, "", h)
        if (h != "" && h !~ /[*?!|]/ && !seen[h]++) {
          printf "\033[33m󰣀\033[39m ssh %s\tssh-known\n", h
        }
      }
    }
    END {
      if (!hist_flushed) {
        for (i = hist_n; i >= 1; i--) {
          if (!seen[hist[i]]++) {
            printf "\033[33m󰣀\033[39m ssh %s\tssh-history\n", hist[i]
          }
        }
      }
    }
  ' src=history <( [[ -r "$bash_hist" ]] && cat "$bash_hist" || true; [[ -r "$zsh_hist" ]] && cat "$zsh_hist" || true ) \
    src=config <( [[ -r "$config" ]] && cat "$config" || true ) \
    src=known_hosts <( [[ -r "$known_hosts" ]] && cat "$known_hosts" || true ) \
    | awk -v ignored_file="$ignored_file" '
      # Drop hidden targets (^x in the picker) by exact target match so hiding
      # a bare host (e.g. worker.example.org) still keeps user@host entries
      # (e.g. root@worker.example.org).
      BEGIN {
        while ((getline line < ignored_file) > 0) {
          h = tolower(line)
          gsub(/^[[:space:]]+|[[:space:]]+$/, "", h)
          if (h != "" && h !~ /^#/) hidden[h] = 1
        }
        close(ignored_file)
      }
      {
        plain = $0
        gsub(/\033\[[0-9;]*m/, "", plain)
        split(plain, p, /[[:space:]]+/)
        target = tolower(p[3])
        if (target in hidden) next
        print
      }
    '
}

footer_for_kind() {
  local kind=${1:-}
  local filters="Filters: ^t tmux  ^z zoxide  ^a all  ^s ssh"
  case "$kind" in
    tmux)        printf '%s  │  Session: ^x kill' "$filters" ;;
    ssh-known)   printf '%s  │  SSH: ^x hide' "$filters" ;;
    ssh-history) printf '%s  │  History: ^x remove' "$filters" ;;
    *)           printf '%s' "$filters" ;;
  esac
}

remove_ssh_history() {
  local item=${1:-}
  local dest="${item#󰣀 ssh }"
  [[ -n "$dest" ]] || return 0
  local histfile tmp
  for histfile in "${SSH_HISTORY_FILE:-$HOME/.zsh_history}" "${SSH_BASH_HISTORY_FILE:-$HOME/.bash_history}"; do
    [[ -r "$histfile" && -w "$histfile" ]] || continue
    tmp=$(mktemp "$(dirname "$histfile")/.tmux-sessions-hist.XXXXXX")
    awk -v target="$dest" '
      BEGIN {
        IGNORECASE = 1
        split("b c D E e F I i J L l m O o p Q R S W w", tmp, " ")
        for (k in tmp) arg_flag["-" tmp[k]] = 1
      }
      {
        line = $0
        sub(/^: [0-9]+:[0-9]+;/, "", line)
        if (line ~ /^[[:space:]]*ssh[[:space:]]+/) {
          n = split(line, tok, /[[:space:]]+/)
          skip = 0
          dest = ""
          for (i = 2; i <= n; i++) {
            t = tok[i]
            if (skip) { skip = 0; continue }
            if (t == "--") {
              if (i + 1 <= n) dest = tok[i + 1]
              break
            }
            if (t in arg_flag) { skip = 1; continue }
            if (t ~ /^-/) continue
            dest = t
            break
          }
          if (tolower(dest) == tolower(target)) next
        }
        print
      }
    ' "$histfile" > "$tmp"
    cat "$tmp" > "$histfile"
    rm -f "$tmp"
  done
}

hide_ssh_host() {
  # Hide a host from the SSH list by appending it to the local ignore file.
  # known_hosts and ssh config are never modified.
  local item host ignored_file
  item=$(printf '%s' "${1:-}" | awk '{ gsub(/\033\[[0-9;]*m/, ""); print }')
  host="${item#󰣀 ssh }"
  ignored_file="${SSH_IGNORED_HOSTS_FILE:-${XDG_STATE_HOME:-$HOME/.local/state}/tmux-sessions/ignored-ssh-hosts}"
  [[ -n "$host" && "$host" != "$item" ]] || return 0
  mkdir -p "$(dirname "$ignored_file")"
  printf '%s\n' "$host" >> "$ignored_file"
}

open_ssh_session() {
  local host=$1
  if [[ ! "$host" =~ ^[[:alnum:]_][[:alnum:]_.:@%-]*$ ]]; then
    tmux display-message "Invalid SSH host: $host"
    return 1
  fi

  local session_name="ssh/${host//[.:]/_}"
  if ! tmux has-session -t "=$session_name" 2>/dev/null; then
    tmux new-session -d -s "$session_name" -n "$host" ssh -t -- "$host"
    tmux set-option -t "$session_name" @ssh-host "$host"
    tmux set-option -w -t "=$session_name:" automatic-rename off
    tmux set-option -w -t "=$session_name:" remain-on-exit failed
  fi
  tmux switch-client -t "=$session_name"
}

# Internal subcommands used by fzf reload/preview/action bindings.
case "${1:-}" in
  --list-tmux)
    list_tmux_sessions
    exit 0
    ;;
  --list-zoxide)
    list_zoxide_dirs
    exit 0
    ;;
  --list-all)
    list_all_sessions
    exit 0
    ;;
  --ssh-hosts)
    list_ssh_hosts
    exit 0
    ;;
  --footer)
    footer_for_kind "${2:-}"
    exit 0
    ;;
  --kill-session)
    item=${2:-}
    session="${item#* }"
    [[ -n "$session" ]] && tmux kill-session -t "=$session" 2>/dev/null || true
    exit 0
    ;;
  --remove-ssh-history)
    remove_ssh_history "${2:-}"
    exit 0
    ;;
  --hide-ssh-host)
    hide_ssh_host "${2:-}"
    exit 0
    ;;
  --ctrl-x)
    kind=${2:-}
    case "$kind" in
      tmux)
        printf 'execute-silent(tmux-sessions --kill-session {1})+reload(tmux-sessions --list-tmux)'
        ;;
      ssh-history)
        printf 'execute-silent(tmux-sessions --remove-ssh-history {1})+reload(tmux-sessions --ssh-hosts)'
        ;;
      ssh-known)
        printf 'execute-silent(tmux-sessions --hide-ssh-host {1})+reload(tmux-sessions --ssh-hosts)'
        ;;
    esac
    exit 0
    ;;
  --preview)
    item=${2:-}
    case "$item" in
      "󰣀 ssh/"*)
        sesh preview "${item#󰣀 }"
        ;;
      "󰣀 ssh "*)
        host="${item#󰣀 ssh }"
        printf 'SSH Host: %s\n\n' "$host"
        ssh -G -- "$host" 2>/dev/null | awk '/^(hostname|user|port|identityfile|proxyjump) / { print }'
        ;;
      *)
        sesh preview "$item"
        ;;
    esac
    exit 0
    ;;
esac

width=$(get_tmux_option "@tmux-sessions-width" "80%")
height=$(get_tmux_option "@tmux-sessions-height" "65%")

mode_file=$(mktemp)
trap 'rm -f "$mode_file"' EXIT
printf 'auto' > "$mode_file"

# Reload active sessions, SSH hosts (when query starts with "ssh "), or sessions + zoxide
# while in auto mode, so manual tabs (^z zoxide, ^a all, ^s ssh) keep their list while filtering.
change_cmd="mode=\$(cat \"$mode_file\"); if [ \"\$mode\" = auto ]; then case \"\$FZF_QUERY\" in '') echo 'reload(tmux-sessions --list-tmux)+change-list-label( Active Sessions )' ;; 'ssh '*) echo 'reload(tmux-sessions --ssh-hosts)+change-list-label( SSH Hosts )' ;; *) echo 'reload(tmux-sessions --list-all)+change-list-label( Sessions & Zoxide )' ;; esac; fi"

rc=0
output=$(list_tmux_sessions | fzf --tmux "center,${width},${height}" \
  --ansi \
  --delimiter=$'\t' \
  --with-nth=1 \
  --print-query \
  --no-sort \
  --layout=reverse \
  --style=full \
  --border=rounded \
  --border-label="  Sessions " \
  --border-label-pos=3 \
  --input-border \
  --input-label=" Search " \
  --list-border \
  --list-label=" Active Sessions " \
  --preview-border \
  --preview-label=" Preview " \
  --footer="Filters: ^t tmux  ^z zoxide  ^a all  ^s ssh" \
  --footer-border=none \
  --prompt="❯ " \
  --pointer="▶" \
  --preview='tmux-sessions --preview {1}' \
  --preview-window="right:55%" \
  --bind "focus:transform-footer:tmux-sessions --footer {2}" \
  --bind "result:transform-footer:tmux-sessions --footer {2}" \
  --bind "change:transform:$change_cmd" \
  --bind "ctrl-t:execute-silent(printf auto > \"$mode_file\")+reload(tmux-sessions --list-tmux)+change-list-label( Active Sessions )" \
  --bind "ctrl-z:execute-silent(printf zoxide > \"$mode_file\")+reload(tmux-sessions --list-zoxide)+change-list-label( Zoxide )" \
  --bind "ctrl-a:execute-silent(printf all > \"$mode_file\")+reload(tmux-sessions --list-all)+change-list-label( Sessions & Zoxide )" \
  --bind "ctrl-s:execute-silent(printf ssh > \"$mode_file\")+reload(tmux-sessions --ssh-hosts)+change-list-label( SSH Hosts )" \
  --bind "ctrl-x:transform:tmux-sessions --ctrl-x {2}" \
  --color="bg:#0c1014,bg+:#0a3749,fg:#99d1ce,fg+:#99d1ce,hl:#2aa889,hl+:#edb443,info:#599cab,prompt:#599cab,pointer:#edb443,marker:#2aa889,spinner:#599cab,header:#599cab,border:#599cab,label:#99d1ce,gutter:#0c1014,preview-bg:#0c1014,preview-fg:#99d1ce,preview-border:#195466,input-border:#195466,list-border:#195466,footer:#599cab"
) || rc=$?

# 0 = selected an entry, 1 = no match (Enter pressed with query), 130 = cancelled.
if [[ $rc -ne 0 && $rc -ne 1 ]]; then
  exit 0
fi

query=$(printf '%s\n' "$output" | sed -n '1p')
selection=$(printf '%s\n' "$output" | sed -n '2p')
selection="${selection%%$'\t'*}"

if [[ -n "$selection" ]]; then
  case "$selection" in
    "󰣀 ssh/"*)
      tmux switch-client -t "=${selection#󰣀 }"
      ;;
    "󰣀 ssh "*)
      open_ssh_session "${selection#󰣀 ssh }"
      ;;
    *)
      sesh connect "$selection"
      ;;
  esac
  exit 0
fi

[[ -n "$query" ]] || exit 0

case "$query" in
  "ssh "*)
    open_ssh_session "${query#ssh }"
    ;;
  ssh:*)
    open_ssh_session "${query#ssh:}"
    ;;
  "~")
    [[ -d "$HOME" ]] && sesh connect "$HOME"
    ;;
  \~/*)
    target="$HOME/${query#\~/}"
    [[ -d "$target" ]] && sesh connect "$target"
    ;;
  *)
    [[ -d "$query" ]] && sesh connect "$query"
    ;;
esac
