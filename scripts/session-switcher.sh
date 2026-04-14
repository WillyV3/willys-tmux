#!/bin/bash
# Enhanced tmux session switcher with gum/fzf
# Shows: session name, window count, working directories, running processes

CURRENT_SESSION=$(tmux display-message -p '#S')

# Build session info
sessions=()
while IFS= read -r session; do
    # Skip current session
    [[ "$session" == "$CURRENT_SESSION" ]] && continue

    # Get window count
    window_count=$(tmux list-windows -t "$session" 2>/dev/null | wc -l)

    # Get all unique working directories in this session
    cwds=$(tmux list-panes -t "$session" -F "#{pane_current_path}" 2>/dev/null | sort -u | head -3)
    cwd_line=$(echo "$cwds" | tr '\n' ', ' | sed 's/,$//' | sed 's/,/, /g')

    # Get running processes (excluding shell)
    procs=$(tmux list-panes -t "$session" -F "#{pane_current_command}" 2>/dev/null | grep -v -E '^(bash|zsh|fish|sh)$' | sort -u | tr '\n' ', ' | sed 's/,$//' | sed 's/,/, /g')

    # Format: session_name | windows: N | cwd | processes
    if [[ -n "$procs" ]]; then
        sessions+=("$session │ $window_count win │ $cwd_line │ $procs")
    else
        sessions+=("$session │ $window_count win │ $cwd_line")
    fi
done < <(tmux list-sessions -F "#{session_name}" 2>/dev/null)

# Exit if no other sessions
if [[ ${#sessions[@]} -eq 0 ]]; then
    echo "No other sessions available"
    exit 0
fi

# Use gum if available, fallback to fzf
if command -v gum &>/dev/null; then
    header=$(gum style --align center $'\n'"$(printf '\U0000f0ec')  Switch to session  $(printf '\U0000f11a')"$'\n')
    selected=$(printf '%s\n' "${sessions[@]}" | gum choose --cursor "  $(printf '\U0000f08e')  " --header "$header" --height 15 --padding "0 8")
else
    selected=$(printf '%s\n' "${sessions[@]}" | fzf --reverse --header "$(printf '\U0000f08e') Switch to session")
fi

# Extract session name (before first │)
if [[ -n "$selected" ]]; then
    session_name=$(echo "$selected" | sed 's/ │.*//')
    tmux switch-client -t "$session_name"
fi
