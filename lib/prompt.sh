#!/bin/bash
# Interactive prompts.

# Usage: ask_yes_no QUESTION   (returns 0 for yes, 1 for no)
ask_yes_no() {
    local question="$1"
    local response

    while true; do
        read -r -p "$question [y/n]: " response
        case "$response" in
            [yY][eE][sS] | [yY]) return 0 ;;
            [nN][oO] | [nN]) return 1 ;;
            *) echo "Please answer yes or no." ;;
        esac
    done
}

# Usage: ask_choice QUESTION OPTION...   (prints the chosen 1-based index; menu goes to stderr)
ask_choice() {
    local question="$1"
    shift
    local options=("$@")
    local response
    local i

    echo "$question" >&2
    for i in "${!options[@]}"; do
        echo "  $((i + 1))) ${options[$i]}" >&2
    done

    while true; do
        read -r -p "Choose [1-${#options[@]}]: " response
        if [[ "$response" =~ ^[0-9]+$ ]] && (( response >= 1 && response <= ${#options[@]} )); then
            echo "$response"
            return 0
        fi
        echo "Please enter a number from 1 to ${#options[@]}." >&2
    done
}
