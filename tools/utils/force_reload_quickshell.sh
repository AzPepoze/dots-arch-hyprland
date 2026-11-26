#!/bin/bash
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../../lib/init.sh"

_header "Force Reloading QuickShell"
_log INFO "Stopping every running QuickShell process..."
pkill -x quickshell 2>/dev/null || true
pkill -x qs 2>/dev/null || true
for _ in 1 2 3 4 5 6 7 8 9 10; do
    pgrep -x quickshell >/dev/null || pgrep -x qs >/dev/null || break
    sleep 0.3
done
pkill -9 -x quickshell 2>/dev/null || true
pkill -9 -x qs 2>/dev/null || true

if pgrep -x quickshell >/dev/null || pgrep -x qs >/dev/null; then
    _log ERROR "QuickShell is still running. Not starting a second copy."
    exit 1
fi
_log INFO "Starting one QuickShell instance..."
nohup quickshell -c shell > /dev/null 2>&1 &
_log SUCCESS "QuickShell reload triggered successfully."
