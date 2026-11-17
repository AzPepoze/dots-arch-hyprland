#!/bin/bash
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../../lib/init.sh"

_header "Force Reloading QuickShell"
_log INFO "Stopping running QuickShell processes..."
quickshell -c end4-pC kill 2>/dev/null || true
sleep 0.5
_log INFO "Starting new QuickShell instance..."
nohup quickshell -c end4-pC > /dev/null 2>&1 &
_log SUCCESS "QuickShell reload triggered successfully."