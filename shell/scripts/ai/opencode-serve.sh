#!/usr/bin/env bash
# Runs `opencode serve` for the shell and stops it when the shell exits.
# Args: <plugins dir> <plugin source> <plugin link> <work dir> <port>
# Env: QS_SHELL_PID (the shell's pid), XDG_RUNTIME_DIR (holds the server pid file),
#      OPENCODE_SERVER_PASSWORD (read by opencode, never in argv)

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

# The config sits in the plugin's folder (shell/opencode/), one level above plugins/.
linkConfig() {
    local pluginsDir="$1" pluginSource="$2"
    local configSource configLink
    configSource="$(dirname "$(dirname "$pluginSource")")/opencode.json"
    configLink="$(dirname "$pluginsDir")/opencode.json"
    ln -sfn "$configSource" "$configLink"
}

pidFileFor() {
    local runtimeDir="$1" shellPid="$2"
    printf '%s/quickshell-ai/server-%s.pid' "$runtimeDir" "$shellPid"
}

isOpencodeServe() {
    local pid="$1" cmdline
    cmdline=$(tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null) || return 1
    [[ "$cmdline" == *"opencode serve"* ]]
}

# A server left by a killed watchdog (qs reload) is stopped before a new one starts.
killStaleServer() {
    local pidFile="$1" stalePid
    [[ -f "$pidFile" ]] || return 0
    stalePid=$(<"$pidFile")
    if [[ "$stalePid" =~ ^[0-9]+$ ]] && isOpencodeServe "$stalePid"; then
        kill "$stalePid" 2>/dev/null
    fi
}

writeServerPid() {
    local pidFile="$1"
    mkdir -p "$(dirname "$pidFile")" && printf '%s\n' "$serverPid" > "$pidFile"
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
    # Keeps the user's ~/.claude/CLAUDE.md and skills out of the shell assistant's prompt.
    OPENCODE_DISABLE_CLAUDE_CODE=1 opencode serve --hostname 127.0.0.1 --port "$port" &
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
    local pidFile
    : "${XDG_RUNTIME_DIR:?XDG_RUNTIME_DIR is not set}"
    pidFile=$(pidFileFor "$XDG_RUNTIME_DIR" "$QS_SHELL_PID")
    linkPlugin "$pluginsDir" "$pluginSource" "$pluginLink"
    linkConfig "$pluginsDir" "$pluginSource"
    cd "$workDir" || exit 1
    trap 'stopServer; exit 0' TERM INT
    killStaleServer "$pidFile"
    startServer "$port"
    writeServerPid "$pidFile"
    watchShell
    stopServer
}

main "$@"
