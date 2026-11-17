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
