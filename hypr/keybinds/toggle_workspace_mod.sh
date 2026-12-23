#!/usr/bin/env bash

# ============================
# Config
# ============================

# Same path as read_workspace_mod in custom/keybinds.lua
STATE_FILE="$HOME/.local/state/hypr/workspace_mod"

# ============================
# Main logic
# ============================

next_mod() {
    local current_mod
    current_mod=$(cat "$STATE_FILE" 2>/dev/null)
    if [ "$current_mod" = "ALT" ]; then
        echo "SUPER"
    else
        echo "ALT"
    fi
}

main() {
    local new_mod
    new_mod=$(next_mod)
    mkdir -p "$(dirname "$STATE_FILE")"
    echo "$new_mod" > "$STATE_FILE"
    notify-send -t 2000 -a "Hyprland" "Workspace Modifier" "Switched to $new_mod" -i "keyboard"
    hyprctl reload
}

# ============================
# Entry point
# ============================

main
