#!/bin/bash
# Session switcher for tmux — fuzzy pick, switch, create, rename, kill, without leaving the list.
#
#   type + enter   switch to the match, or create it if nothing matches
#   ctrl-r         rename the highlighted session (edit its name in place)
#   ctrl-x         kill the highlighted session (asks y / n in the header first)
#   esc            close
#
# Runs in a tmux display-popup, so it never creates a window or leaves you on a stray one.
# Colours track the active Omarchy theme on every open. Needs: tmux, fzf, omarchy-theme-color.
set -u

die() { tmux display-message "session-switcher: $*" 2>/dev/null || echo "session-switcher: $*" >&2; exit 1; }
[ -n "${TMUX:-}" ] || die "run this inside tmux"
command -v fzf >/dev/null || die "fzf is not installed"

here=$(tmux display-message -p '#S')

# One row per OTHER session, most-recently-active first, as: "<name>\t<dim>N win · progs</dim>".
# The name is field 1 in BOTH fzf (tab delimiter) and the shell, so {1} and $1 always agree —
# that symmetry is the whole reason this uses a tab, not padding or a leading space.
sessions() {
  tmux list-panes -a -F $'#{session_activity}\t#{session_name}\t#{session_windows}\t#{pane_current_command}' |
    awk -F'\t' -v here="$here" '
      $2 == here { next }
      !($4 ~ /^(bash|zsh|fish|sh)$/) && !seen[$2,$4]++ { prog[$2] = prog[$2] (prog[$2] ? ", " : "") $4 }
      { act[$2]=$1; win[$2]=$3 }
      END { for (s in act) printf "%s\t%s\t%s\t%s\n", act[s], s, win[s], prog[s] }' |
    sort -rn | cut -f2- |
    while IFS=$'\t' read -r name wins progs; do
      printf '%s\t\e[2m%s win%s\e[0m\n' "$name" "$wins" "${progs:+ · $progs}"
    done
}
[[ ${1:-} == --list ]] && { sessions; exit 0; }

# Rename mode (invoked by the ctrl-r binding): edit the current name in place, then apply.
[[ ${1:-} == --rename ]] && {
  old=${2:-}; [ -n "$old" ] || exit 0
  printf '\n  rename \e[1m%s\e[0m → ' "$old"
  read -e -i "$old" -r new
  [ -n "$new" ] && [ "$new" != "$old" ] && tmux rename-session -t "$old" "$new" 2>/dev/null
  exit 0
}

color() { omarchy-theme-color "$1"; }
fg=$(color foreground) bg=$(color background) accent=$(color accent) muted=$(color muted)

header='󰌑 switch   ^r rename   ^x kill   ·   type a name + 󰌑 to create'
confirm="[ -n {1} ] && printf '  kill \e[1m%s\e[0m ?   y / n' {1} || echo '$header'"
preview='tmux list-windows -t {1} -F "  #{window_index}: #{window_name}"; echo
         tmux list-panes -s -t {1} -F "    #{window_index}.#{pane_index}  #{pane_current_command}  #{pane_current_path}"'

mapfile -t out < <(sessions | fzf --ansi --layout=reverse --delimiter='\t' --with-nth=1,2 --nth=1 --print-query \
  --margin=8%,12% --border=rounded --border-label='  sessions ' --border-label-pos=3 \
  --prompt='  ' --pointer='' --info=inline-right \
  --header="$header" --header-first \
  --preview="$preview" --preview-window='right,52%,border-left' \
  --bind='scroll-up:ignore,scroll-down:ignore' \
  --bind='start:unbind(y,n)' \
  --bind="ctrl-r:execute($0 --rename {1})+reload($0 --list)" \
  --bind="ctrl-x:transform-header($confirm)+rebind(y,n)" \
  --bind="y:execute-silent([ -n {1} ] && tmux kill-session -t {1})+reload($0 --list)+change-header($header)+unbind(y,n)" \
  --bind="n:change-header($header)+unbind(y,n)" \
  --color="fg:$fg,bg:-1,gutter:-1,hl:$accent,fg+:$bg,bg+:$accent,hl+:$bg:underline,info:$muted,prompt:$accent,pointer:$bg,header:$muted,border:$accent,label:$accent,preview-fg:$fg,preview-bg:-1")

query=${out[0]:-} pick=${out[1]:-}
if [[ -n $pick ]]; then
  tmux switch-client -t "${pick%%$'\t'*}"          # name = field 1 (up to the tab)
elif [[ -n $query ]]; then
  tmux new-session -d -s "$query" && tmux switch-client -t "$query"
fi
