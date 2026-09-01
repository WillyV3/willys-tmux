#!/bin/bash
# Session switcher. Contract: prefix+s, type a few letters, Enter, you're there.
# Enter on a name that matches nothing creates that session. ctrl-x kills the highlighted one
# after a y/N confirmation.
# Runs in a throwaway tmux WINDOW, not a popup: popups are composited over the pane beneath
# and repaint whenever it changes; a window has nothing beneath it. Mouse is off so a resting
# trackpad can't scroll the list. Colours come from the active Omarchy theme on every open.
set -u

die() { tmux display-message "session-switcher: $*"; exit 1; }
command -v fzf >/dev/null || die "fzf is not installed"

here=$(tmux display-message -p '#S')

# name  N win  programs — most recently active first, this session excluded, one tmux call.
sessions() {
  tmux list-panes -a -F $'#{session_activity}\t#{session_name}\t#{session_windows}\t#{pane_current_command}' |
    awk -F'\t' -v here="$here" '
      $2 == here            { next }
      !($4 ~ /^(bash|zsh|fish|sh)$/) && !seen[$2, $4]++ { prog[$2] = prog[$2] (prog[$2] ? ", " : "") $4 }
                            { act[$2] = $1; win[$2] = $3 }
      END { for (s in act) printf "%s\t%s\t%s\t%s\n", act[s], s, win[s], prog[s] }' |
    sort -rn | cut -f2- |
    while IFS=$'\t' read -r name wins progs; do
      printf '%-24s\e[2m%-7s %s\e[0m\n' "$name" "$wins win" "$progs"
    done
}
[[ ${1:-} == --list ]] && { sessions; exit 0; }

color() { omarchy-theme-color "$1"; }
fg=$(color foreground) bg=$(color background) accent=$(color accent) muted=$(color muted)

preview='tmux list-windows -t {1} -F "#{window_index}: #{window_name}"; echo
         tmux list-panes -s -t {1} -F "  #{window_index}.#{pane_index}  #{pane_current_command}  #{pane_current_path}"'

mapfile -t out < <(sessions | fzf --ansi --no-mouse --layout=reverse --delimiter='\s+' --print-query \
  --margin=8%,12% --border=rounded --border-label='  sessions ' --border-label-pos=3 \
  --prompt='  ' --pointer='▶' --info=inline-right \
  --header='enter: switch   new name + enter: create   ctrl-x: kill (confirms)' --header-first \
  --preview="$preview" --preview-window='right,52%,border-left' \
  --bind="ctrl-x:execute(printf '\\nkill session {1}? [y/N] '; read -rn1 yn; [[ \$yn == [yY] ]] && tmux kill-session -t {1})+reload($0 --list)" \
  --color="fg:$fg,bg:-1,gutter:-1,hl:$accent,fg+:$bg,bg+:$accent,hl+:$bg:underline,info:$muted,prompt:$accent,pointer:$bg,header:$muted,border:$accent,label:$accent,preview-fg:$fg,preview-bg:-1")

query=${out[0]:-} pick=${out[1]:-}
if [[ -n $pick ]]; then
  tmux switch-client -t "${pick%%[[:space:]]*}"
elif [[ -n $query ]]; then
  tmux new-session -d -s "$query" && tmux switch-client -t "$query"
fi
