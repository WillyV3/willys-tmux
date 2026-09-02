#!/bin/bash
# Session switcher for tmux — fuzzy pick, switch, create, rename, kill, without leaving the list.
# Each row is tagged with an icon for whatever's running in it (claude, vim, node, ssh, …).
#
#   type + enter   switch to the match, or create it if nothing matches
#   ctrl-r         rename the highlighted session (edit its name in place)
#   ctrl-x         kill the highlighted session (asks y / n in the header first)
#   esc            close
#
# Runs in a tmux display-popup, so it never creates a window. Colours track the active Omarchy
# theme. Icons are core Nerd Font glyphs (render in JetBrainsMono NF, the Omarchy default).
# Row layout is icon<TAB>name<TAB>meta — the NAME is field 2 in BOTH fzf ({2}) and the shell
# (cut -f2), so selection can never grab the wrong column. Needs: tmux, fzf, omarchy-theme-color.
set -u

die() { tmux display-message "session-switcher: $*" 2>/dev/null || echo "session-switcher: $*" >&2; exit 1; }
[ -n "${TMUX:-}" ] || die "run this inside tmux"
command -v fzf >/dev/null || die "fzf is not installed"

# Primary running program -> a meaningful, unique glyph.
icon_for() {
  case ${1,,} in
    claude|claude-*)                printf '' ;;  #  chat — an agent session
    nvim|vim|vi|hx|helix)           printf '' ;;  #  editor
    node|npm|npx|bun|deno|pnpm)     printf '' ;;  #  node
    python|python3|py|uv|ipython)   printf '' ;;  #  python
    go|air)                         printf '' ;;  #  go
    ssh|mosh|et)                    printf '' ;;  #  remote host
    btop|htop|top|glances)          printf '' ;;  #  monitor
    git|gittui|lazygit|tig|gh)      printf '' ;;  #  git
    docker|k9s|kubectl)             printf '' ;;  #  containers
    bash|zsh|fish|sh|'')            printf '' ;;  #  shell
    *)                              printf '' ;;  #  other
  esac
}

here=$(tmux display-message -p '#S')

sessions() {
  tmux list-panes -a -F $'#{session_activity}\t#{session_name}\t#{session_windows}\t#{pane_current_command}' |
    awk -F'\t' -v here="$here" '
      $2 == here { next }
      !($4 ~ /^(bash|zsh|fish|sh)$/) && !seen[$2,$4]++ { prog[$2] = prog[$2] (prog[$2] ? ", " : "") $4 }
      { act[$2]=$1; win[$2]=$3 }
      END { for (s in act) printf "%s\t%s\t%s\t%s\n", act[s], s, win[s], prog[s] }' |
    sort -rn | cut -f2- |
    while IFS=$'\t' read -r name wins progs; do
      first=${progs%%,*}
      printf '%s\t%s\t\e[2m%s win%s\e[0m\n' "$(icon_for "$first")" "$name" "$wins" "${progs:+ · $progs}"
    done
}
[[ ${1:-} == --list ]] && { sessions; exit 0; }

# Rename mode (ctrl-r): edit the current name in place, then apply.
[[ ${1:-} == --rename ]] && {
  old=${2:-}; [ -n "$old" ] || exit 0
  printf '\n  rename \e[1m%s\e[0m → ' "$old"
  read -e -i "$old" -r new
  [ -n "$new" ] && [ "$new" != "$old" ] && tmux rename-session -t "$old" "$new" 2>/dev/null
  exit 0
}

color() { omarchy-theme-color "$1"; }
fg=$(color foreground) bg=$(color background) accent=$(color accent) muted=$(color muted)

header=' switch    ctrl-r rename    ctrl-x kill    ·    type a name +  to create'
confirm="[ -n {2} ] && printf '  kill \e[1m%s\e[0m ?   y / n' {2} || echo '$header'"
preview='tmux list-windows -t {2} -F "  #{window_index}: #{window_name}"; echo
         tmux list-panes -s -t {2} -F "    #{window_index}.#{pane_index}  #{pane_current_command}  #{pane_current_path}"'

mapfile -t out < <(sessions | fzf --ansi --layout=reverse --delimiter='\t' --with-nth=1,2,3 --nth=2 --print-query \
  --margin=8%,12% --border=rounded --border-label='  sessions ' --border-label-pos=3 \
  --prompt='  ' --pointer='' --info=inline-right \
  --header="$header" --header-first \
  --preview="$preview" --preview-window='right,52%,border-left' \
  --bind='scroll-up:ignore,scroll-down:ignore' \
  --bind='start:unbind(y,n)' \
  --bind="ctrl-r:execute($0 --rename {2})+reload($0 --list)" \
  --bind="ctrl-x:transform-header($confirm)+rebind(y,n)" \
  --bind="y:execute-silent([ -n {2} ] && tmux kill-session -t {2})+reload($0 --list)+change-header($header)+unbind(y,n)" \
  --bind="n:change-header($header)+unbind(y,n)" \
  --color="fg:$fg,bg:-1,gutter:-1,hl:$accent,fg+:$bg,bg+:$accent,hl+:$bg:underline,info:$muted,prompt:$accent,pointer:$bg,header:$muted,border:$accent,label:$accent,preview-fg:$fg,preview-bg:-1")

query=${out[0]:-} pick=${out[1]:-}
if [[ -n $pick ]]; then
  tmux switch-client -t "$(printf '%s' "$pick" | cut -f2)"    # name = field 2 (tab-delimited)
elif [[ -n $query ]]; then
  tmux new-session -d -s "$query" && tmux switch-client -t "$query"
fi
