#!/bin/bash
# Session switcher. Contract: prefix+s, type a few letters, Enter, you're there.
# Enter on a name that matches nothing creates that session. ctrl-x asks "kill? y/n" in the
# header and kills the highlighted session on y — you never leave the picker.
# Runs in a display-popup (no window is created, so it can't litter your session list or
# leave you on a leftover window). fzf keeps the mouse so tmux doesn't drop the pane into
# copy-mode on a wheel event, but wheel scrolling is ignored so a resting trackpad can't
# scroll the list.
# Colours come from the active Omarchy theme on every open.
set -u

die() { tmux display-message "session-switcher: $*"; exit 1; }
command -v fzf >/dev/null || die "fzf is not installed"

here=$(tmux display-message -p '#S')

# icon  name  N win  programs — most recently active first, this session excluded, one tmux call.
# Field 1 is the icon, so actions use {2} for the name.
sessions() {
  tmux list-panes -a -F $'#{session_activity}\t#{session_name}\t#{session_windows}\t#{pane_current_command}' |
    awk -F'\t' -v here="$here" '
      $2 == here            { next }
      !($4 ~ /^(bash|zsh|fish|sh)$/) && !seen[$2, $4]++ { prog[$2] = prog[$2] (prog[$2] ? ", " : "") $4 }
                            { act[$2] = $1; win[$2] = $3 }
      END { for (s in act) printf "%s\t%s\t%s\t%s\n", act[s], s, win[s], prog[s] }' |
    sort -rn | cut -f2- |
    while IFS=$'\t' read -r name wins progs; do
      printf ' %-24s\e[2m%-7s %s\e[0m\n' "$name" "$wins win" "$progs"
    done
}
[[ ${1:-} == --list ]] && { sessions; exit 0; }

color() { omarchy-theme-color "$1"; }
fg=$(color foreground) bg=$(color background) accent=$(color accent) muted=$(color muted)

header='󰌑 switch    type a new name 󰌑 create    ctrl-x kill'
ask="[ -n {2} ] && printf '  kill %s ?    y / n' {2} || echo '$header'"
preview='tmux list-windows -t {2} -F "  #{window_index}: #{window_name}"; echo
         tmux list-panes -s -t {2} -F "    #{window_index}.#{pane_index}  #{pane_current_command}  #{pane_current_path}"'

mapfile -t out < <(sessions | fzf --ansi --layout=reverse --delimiter='\s+' --nth=2.. --print-query \
  --margin=8%,12% --border=rounded --border-label='  sessions ' --border-label-pos=3 \
  --prompt='  ' --pointer='' --info=inline-right \
  --header="$header" --header-first \
  --preview="$preview" --preview-window='right,52%,border-left' \
  --bind='scroll-up:ignore,scroll-down:ignore' \
  --bind='start:unbind(y,n)' \
  --bind="ctrl-x:transform-header($ask)+rebind(y,n)" \
  --bind="y:execute-silent([ -n {2} ] && tmux kill-session -t {2})+reload($0 --list)+change-header($header)+unbind(y,n)" \
  --bind="n:change-header($header)+unbind(y,n)" \
  --color="fg:$fg,bg:-1,gutter:-1,hl:$accent,fg+:$bg,bg+:$accent,hl+:$bg:underline,info:$muted,prompt:$accent,pointer:$bg,header:$muted,border:$accent,label:$accent,preview-fg:$fg,preview-bg:-1")

query=${out[0]:-} pick=${out[1]:-}
if [[ -n $pick ]]; then
  name=${pick#"${pick%%[![:space:]]*}"}   # drop leading spaces
  name=${name%%[[:space:]]*}              # keep the first token = session name
  tmux switch-client -t "$name"
elif [[ -n $query ]]; then
  tmux new-session -d -s "$query" && tmux switch-client -t "$query"
fi
