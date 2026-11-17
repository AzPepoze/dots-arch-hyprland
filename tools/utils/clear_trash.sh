#!/bin/bash
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../../lib/init.sh"

_header "Emptying Trash Files"
_log INFO "Cleaning trash directory..."
sudo rm -rf $HOME/.local/share/Trash/files/* $HOME/.local/share/Trash/files/.* 2>/dev/null || true
_log SUCCESS "Trash emptied successfully."