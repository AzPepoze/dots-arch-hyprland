#!/bin/bash
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../../lib/init.sh"

_header "Setting Kitty as Default Terminal"
_log INFO "Installing xdg-terminal-exec..."
paru -S --needed --noconfirm xdg-terminal-exec
_log INFO "Configuring defaults list..."
mkdir -p ~/.config
echo "kitty.desktop" > ~/.config/xdg-terminals.list
_log SUCCESS "Kitty set as default terminal successfully."