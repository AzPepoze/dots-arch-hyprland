#!/usr/bin/env bash
# Runs `opencode serve` for the shell and stops it when the shell exits.
# Args: <plugins dir> <plugin source> <plugin link> <work dir> <port>
# Env: QS_SHELL_PID (the shell's pid), OPENCODE_SERVER_PASSWORD (read by opencode, never in argv)

# ============================
# Config
# ============================
readonly WATCH_INTERVAL_SECONDS=2

# ============================
# State
# ============================
serverPid=""

# ============================
# Helpers
# ============================
linkPlugin() {
    local pluginsDir="$1" pluginSource="$2" pluginLink="$3"
    mkdir -p "$pluginsDir" && ln -sfn "$pluginSource" "$pluginLink"
}

shellIsRunning() {
    kill -0 "$QS_SHELL_PID" 2>/dev/null
}

serverIsRunning() {
    [[ -n "$serverPid" ]] && kill -0 "$serverPid" 2>/dev/null
}

stopServer() {
    if serverIsRunning; then kill "$serverPid" 2>/dev/null; fi
    wait "$serverPid" 2>/dev/null
}

# ============================
# Main logic
# ============================
startServer() {
    local port="$1"
    opencode serve --hostname 127.0.0.1 --port "$port" &
    serverPid=$!
}

# Returns when the shell or the server is gone.
watchShell() {
    while shellIsRunning && serverIsRunning; do
        sleep "$WATCH_INTERVAL_SECONDS" &
        wait $!
    done
}

# ============================
# Entry point
# ============================
main() {
    local pluginsDir="$1" pluginSource="$2" pluginLink="$3" workDir="$4" port="$5"
    linkPlugin "$pluginsDir" "$pluginSource" "$pluginLink"
    cd "$workDir" || exit 1
    trap 'stopServer; exit 0' TERM INT
    startServer "$port"
    watchShell
    stopServer
}

main "$@"
