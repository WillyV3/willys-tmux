#!/bin/bash
# tmux session switcher: fuzzy search (fzf) with a live preview of each session.
# Colours are read from the active Omarchy theme every time it opens, so it can't
# drift from the rice. Enter on a name that matches nothing creates that session.
#   enter   switch          ctrl-x  kill the highlighted session
current=$(tmux display-message -p '#S')

list() { # name  N win  running programs   (most recently active first, current excluded)
  tmux list-sessions -F $'#{session_activity}\t#{session_name}\t#{session_windows}' | sort -rn | cut -f2- |
    while IFS=$'\t' read -r name wins; do
      [[ $name == "$current" ]] && continue
      procs=$(tmux list-panes -s -t "$name" -F '#{pane_current_command}' | grep -vxE 'bash|zsh|fish|sh' | sort -u | paste -sd, -)
      printf '%-24s\e[2m%-7s %s\e[0m\n' "$name" "$wins win" "${procs//,/, }"
    done
}
[[ $1 == --list ]] && { list; exit 0; }

fg=$(omarchy-theme-color foreground)  accent=$(omarchy-theme-color accent)  muted=$(omarchy-theme-color muted)
bg=$(omarchy-theme-color background)
preview='tmux list-windows -t {1} -F "#{window_index}: #{window_name}"; echo; tmux list-panes -s -t {1} -F "  #{window_index}.#{pane_index}  #{pane_current_command}  #{pane_current_path}"'

mapfile -t out < <(list | fzf --ansi --layout=reverse --delimiter='\s+' --print-query \
  --prompt='  ' --pointer='▶' --info=inline-right --border=none \
  --header='enter: switch   new name + enter: create   ctrl-x: kill' --header-first \
  --preview="$preview" --preview-window='right,52%,border-left' \
  --bind="ctrl-x:execute-silent(tmux kill-session -t {1})+reload($0 --list)" \
  --color="fg:$fg,bg:-1,gutter:-1,hl:$accent,fg+:$bg,bg+:$accent,hl+:$bg:underline,info:$muted,prompt:$accent,pointer:$bg,header:$muted,border:$muted,preview-fg:$fg,preview-bg:-1")

query=${out[0]} sel=${out[1]}
if [[ -n $sel ]]; then
  tmux switch-client -t "${sel%%[[:space:]]*}"
elif [[ -n $query ]]; then
  tmux new-session -d -s "$query" && tmux switch-client -t "$query"
fi
