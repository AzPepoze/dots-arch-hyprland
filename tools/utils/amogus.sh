#!/bin/bash
# Prints a cowsay message with the amogus cow.
# Usage: amogus.sh [MESSAGE]     Install the 'amogus' command: amogus.sh --install
SCRIPT_DIR="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
source "$SCRIPT_DIR/../../lib/init.sh"

DEST_FILE="/usr/local/bin/amogus"

install_amogus() {
    if ! command -v cowsay &>/dev/null; then
        install_paru_package "cowsay" "cowsay" || return 1
    fi

    sudo ln -sf "$REPO_DIR/tools/utils/amogus.sh" "$DEST_FILE" || return 1
    sudo chmod +x "$DEST_FILE" || return 1
    _log SUCCESS "amogus installed. Run 'amogus' from anywhere."
    echo "To uninstall, run: sudo rm $DEST_FILE"
}

run_amogus() {
    local message="${1:-When imposter is sus.}"
    cd "$REPO_DIR" || return 1
    cowsay -f ./data/cowsay/amogus.cow "$message"
}

if [ "$1" = "--install" ]; then
    install_amogus
else
    run_amogus "$1"
fi
