# Packaged by home/shell.nix as tmux-session-picker (Bash).
# Session picker powered by sesh + fzf + zoxide.
# Lists active tmux sessions by default; switches to tmux + zoxide results as you type.

set -euo pipefail

header_tmux="Active Sessions  •  ^t tmux  ^z zoxide  ^a all  ^x kill"
header_all="Sessions & Zoxide  •  ^t tmux  ^z zoxide  ^a all  ^x kill"
header_zoxide="Zoxide  •  ^t tmux  ^z zoxide  ^a all  ^x kill"

rc=0
output=$(sesh list -i -t | fzf \
  --ansi \
  --print-query \
  --no-sort \
  --layout=reverse \
  --border=rounded \
  --border-label="  Sessions " \
  --border-label-pos=3 \
  --input-border=bottom \
  --padding=0,1 \
  --margin=0 \
  --header="$header_tmux" \
  --header-first \
  --prompt="❯ " \
  --pointer="▶" \
  --preview="sesh preview {}" \
  --preview-window="right:55%:border-left" \
  --bind "change:transform:[ -z \"\$FZF_QUERY\" ] && echo \"reload(sesh list -i -t)+change-header($header_tmux)\" || echo \"reload(sesh list -i -t -z -d)+change-header($header_all)\"" \
  --bind "ctrl-t:reload(sesh list -i -t)+change-header($header_tmux)" \
  --bind "ctrl-z:reload(sesh list -i -z)+change-header($header_zoxide)" \
  --bind "ctrl-a:reload(sesh list -i -t -z -d)+change-header($header_all)" \
  --bind "ctrl-x:execute-silent(tmux kill-session -t {2..})+reload(sesh list -i -t)" \
  --color="bg:#0c1014,bg+:#0a3749,fg:#99d1ce,fg+:#99d1ce,hl:#2aa889,hl+:#edb443,info:#599cab,prompt:#599cab,pointer:#edb443,marker:#2aa889,spinner:#599cab,header:#599cab,border:#599cab,label:#99d1ce,gutter:#0c1014,preview-bg:#0c1014,preview-fg:#99d1ce,preview-border:#195466"
) || rc=$?

# 0 = selected a result, 1 = no match (Enter pressed with query), 130 = cancelled.
if [[ $rc -ne 0 && $rc -ne 1 ]]; then
  exit 0
fi

query=$(printf '%s\n' "$output" | sed -n '1p')
selection=$(printf '%s\n' "$output" | sed -n '2p')

if [[ -n "$selection" ]]; then
  sesh connect "$selection"
  exit 0
fi

[ -n "$query" ] || exit 0

target="$query"
if [[ "$target" == "~" ]]; then
  target="$HOME"
elif [[ "$target" == \~/* ]]; then
  target="$HOME/${target#\~/}"
fi

[[ -d "$target" ]] || exit 0
sesh connect "$target"
