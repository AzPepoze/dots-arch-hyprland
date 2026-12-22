#!/usr/bin/env bash
# Runs a test QuickShell shell inside the hidden nested Hyprland from tools/nested_hyprland.sh.
# Usage: test_shell.sh start <name> [--from <shell dir>] [--hook <qml file>=<snippet file>]... [--live-tools] [--opencode-config <dir>]
#        test_shell.sh ipc <name> <target> <function> [args...] | shot <name> [out.png] | log <name> | stop <name>
# Stdout carries only the result; logs go to stderr.

# ============================
# Config
# ============================
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(dirname "$SCRIPT_DIR")"
DEFAULT_FROM="$REPO_DIR/shell"
NESTED="$SCRIPT_DIR/nested_hyprland.sh"
STATE_ROOT_NAME="dots-test-shell"
NAME_PATTERN="^[A-Za-z0-9_-]+$"
OUTPUT_NAME="QSTEST"
OPENCODE_RUNTIME_DIR="quickshell-ai"
PLUGIN_REL="opencode/plugins/shell-tools.ts"
LOG_PATTERN="error|warn"
POLL_SECONDS=0.5
READY_TIMEOUT_SECONDS=30
STOP_TIMEOUT_SECONDS=5

# ============================
# State
# ============================
START_FROM=""
START_HOOKS=()
START_LIVE_TOOLS=false
START_OPENCODE_CONFIG=""

# ============================
# Helpers
# ============================
log() {
    printf '%s [%s] %s\n' "$(date +%T)" "$1" "$2" >&2
}

usage() {
    echo "Usage: $0 start <name> [--from <shell dir>] [--hook <qml file>=<snippet file>]... [--live-tools] [--opencode-config <dir>] | ipc <name> <target> <function> [args...] | shot <name> [out.png] | log <name> | stop <name>" >&2
}

now_us() {
    printf '%s' "${EPOCHREALTIME/./}"
}

state_root() {
    printf '%s/%s' "$XDG_RUNTIME_DIR" "$STATE_ROOT_NAME"
}

state_dir() {
    printf '%s/%s' "$(state_root)" "$1"
}

shell_copy_of() {
    printf '%s/shell' "$(state_dir "$1")"
}

profile_of() {
    printf '%s/profile' "$(state_dir "$1")"
}

log_file_of() {
    printf '%s/qs.log' "$(state_dir "$1")"
}

pid_file_of() {
    printf '%s/qs.pid' "$(state_dir "$1")"
}

shot_file_of() {
    printf '%s/shot.png' "$(state_dir "$1")"
}

server_pid_file_of() {
    printf '%s/%s/server-%s.pid' "$XDG_RUNTIME_DIR" "$OPENCODE_RUNTIME_DIR" "$1"
}

hook_target() {
    printf '%s' "${1%%=*}"
}

hook_snippet() {
    printf '%s' "${1#*=}"
}

require_value() {
    if [[ -z "${2:-}" ]]; then
        log ERROR "$1 needs a value."
        return 1
    fi
}

# Prints the index of the first line matching the regex, or -1.
first_index_matching() {
    local -n items="$1"
    local pattern="$2" i
    for i in "${!items[@]}"; do
        if [[ "${items[i]}" =~ $pattern ]]; then
            echo "$i"
            return 0
        fi
    done
    echo -1
}

# Prints the index of the last line matching the regex, or -1.
last_index_matching() {
    local -n items="$1"
    local pattern="$2" i found=-1
    for i in "${!items[@]}"; do
        if [[ "${items[i]}" =~ $pattern ]]; then
            found=$i
        fi
    done
    echo "$found"
}

insert_at() {
    local -n target="$1"
    local index="$2"
    shift 2
    target=("${target[@]:0:index}" "$@" "${target[@]:index}")
}

# Alive and not a zombie.
is_alive() {
    local pid="$1" stat
    [[ "$pid" =~ ^[0-9]+$ ]] || return 1
    [[ -r "/proc/$pid/stat" ]] || return 1
    stat="$(< "/proc/$pid/stat")" || return 1
    stat="${stat##*) }"
    [[ "${stat%% *}" != Z ]]
}

cmdline_of() {
    tr '\0' ' ' < "/proc/$1/cmdline"
}

# Alive, and its cmdline contains the text (used before every kill).
pid_runs() {
    local pid="$1" text="$2"
    is_alive "$pid" && [[ "$(cmdline_of "$pid")" == *"$text"* ]]
}

wait_until_dead() {
    local pid="$1" deadline
    deadline=$(( $(date +%s) + STOP_TIMEOUT_SECONDS ))
    while is_alive "$pid"; do
        if (( $(date +%s) >= deadline )); then
            return 1
        fi
        sleep "$POLL_SECONDS"
    done
    return 0
}

read_qs_pid() {
    local file
    file="$(pid_file_of "$1")"
    [[ -f "$file" ]] || return 1
    cat "$file"
}

# Prints the env file path of a running nested Hyprland; nothing when it is not running.
nested_env_file() {
    "$NESTED" env "$1" 2>/dev/null
}

# Sources the nested env file. Refuses when it targets the caller's own display.
load_nested_env() {
    local name="$1" envFile callerDisplay
    envFile="$(nested_env_file "$name")"
    if [[ -z "$envFile" || ! -f "$envFile" ]]; then
        log ERROR "Nested Hyprland '$name' is not running; run start first. Refusing."
        return 1
    fi
    callerDisplay="${WAYLAND_DISPLAY:-}"
    source "$envFile"
    if [[ "$WAYLAND_DISPLAY" == "$callerDisplay" ]]; then
        log ERROR "Env file targets the caller's own display ($callerDisplay). Refusing."
        return 1
    fi
}

log_errors() {
    local file
    file="$(log_file_of "$1")"
    if [[ ! -f "$file" ]]; then
        log ERROR "No qs log for '$1' at $file"
        return 1
    fi
    sed -E 's/\x1B\[[0-9;]*[A-Za-z]//g' "$file" | grep -iE "$LOG_PATTERN" || true
}

# ============================
# Main logic
# ============================
parse_start_args() {
    START_FROM="$DEFAULT_FROM"
    START_HOOKS=()
    START_LIVE_TOOLS=false
    START_OPENCODE_CONFIG="$HOME/.config/opencode"
    while (( $# > 0 )); do
        case "$1" in
            --from)
                require_value "$@" || return 2
                START_FROM="$2"
                shift 2
                ;;
            --hook)
                require_value "$@" || return 2
                START_HOOKS+=("$2")
                shift 2
                ;;
            --opencode-config)
                if [[ ! -d "${2:-}" ]]; then
                    log ERROR "--opencode-config needs an existing directory."
                    return 1
                fi
                START_OPENCODE_CONFIG="$(realpath "$2")"
                shift 2
                ;;
            --live-tools)
                START_LIVE_TOOLS=true
                shift
                ;;
            *)
                log ERROR "Unknown start option: $1"
                return 2
                ;;
        esac
    done
}

check_start_inputs() {
    local hook
    if [[ ! -d "$START_FROM" ]]; then
        log ERROR "Shell dir not found: $START_FROM"
        return 1
    fi
    for hook in "${START_HOOKS[@]}"; do
        if [[ "$hook" != *=* ]]; then
            log ERROR "--hook needs <qml file>=<snippet file>: $hook"
            return 1
        fi
        if [[ ! -f "$START_FROM/$(hook_target "$hook")" ]]; then
            log ERROR "Hook QML file not found: $START_FROM/$(hook_target "$hook")"
            return 1
        fi
        if [[ ! -f "$(hook_snippet "$hook")" ]]; then
            log ERROR "Hook snippet not found: $(hook_snippet "$hook")"
            return 1
        fi
    done
}

# Inserts the snippet before the file's last line with a brace; adds the Quickshell.Io import if missing.
apply_hook() {
    local file="$1" snippetFile="$2"
    local -a lines snippet
    local importAt closeAt
    mapfile -t lines < "$file"
    mapfile -t snippet < "$snippetFile"
    if ! grep -qx 'import Quickshell.Io' "$file"; then
        importAt="$(first_index_matching lines '^import ')"
        (( importAt >= 0 )) || importAt=0
        insert_at lines "$importAt" 'import Quickshell.Io'
    fi
    closeAt="$(last_index_matching lines '[}]')"
    if (( closeAt < 0 )); then
        log ERROR "No closing brace in $file"
        return 1
    fi
    insert_at lines "$closeAt" "${snippet[@]}"
    printf '%s\n' "${lines[@]}" > "$file"
}

prepare_copy() {
    local name="$1"
    rm -rf "$(shell_copy_of "$name")"
    mkdir -p "$(state_dir "$name")"
    cp -r "$START_FROM" "$(shell_copy_of "$name")"
}

apply_hooks() {
    local name="$1" hook copy
    copy="$(shell_copy_of "$name")"
    for hook in "${START_HOOKS[@]}"; do
        apply_hook "$copy/$(hook_target "$hook")" "$(hook_snippet "$hook")" || return 1
    done
}

remove_live_tools() {
    rm -f "$(shell_copy_of "$1")/$PLUGIN_REL"
}

make_profile() {
    local name="$1" profile
    profile="$(profile_of "$name")"
    rm -rf "$profile"
    mkdir -p "$profile/config" "$profile/state" "$profile/cache" "$profile/data"
    mkdir -p "$profile/state/quickshell/user"
    echo greeted > "$profile/state/quickshell/user/first_run.txt"
    if [[ -e "$START_OPENCODE_CONFIG" ]]; then
        ln -s "$START_OPENCODE_CONFIG" "$profile/config/opencode"
    fi
}

launch_qs() {
    local name="$1" profile
    profile="$(profile_of "$name")"
    setsid env XDG_CONFIG_HOME="$profile/config" XDG_STATE_HOME="$profile/state" \
        XDG_CACHE_HOME="$profile/cache" XDG_DATA_HOME="$profile/data" \
        qs -p "$(shell_copy_of "$name")" -v > "$(log_file_of "$name")" 2>&1 < /dev/null &
    printf '%s\n' "$!" > "$(pid_file_of "$name")"
}

wait_until_ready() {
    local pid="$1" deadline
    deadline=$(( $(date +%s) + READY_TIMEOUT_SECONDS ))
    while is_alive "$pid"; do
        if qs ipc --pid "$pid" show >/dev/null 2>&1; then
            return 0
        fi
        if (( $(date +%s) >= deadline )); then
            return 1
        fi
        sleep "$POLL_SECONDS"
    done
    return 1
}

# Copies, hooks and launches the test shell, then waits for it. Needs the nested Hyprland running.
launch_test_shell() {
    local name="$1" pid
    stop_test_shell "$name"
    prepare_copy "$name" || return 1
    apply_hooks "$name" || return 1
    if [[ "$START_LIVE_TOOLS" != true ]]; then
        remove_live_tools "$name"
    fi
    make_profile "$name"
    load_nested_env "$name" || return 1
    launch_qs "$name"
    pid="$(read_qs_pid "$name")" || return 1
    wait_until_ready "$pid"
}

stop_qs() {
    local pid="$1" copy="$2"
    if ! pid_runs "$pid" "$copy"; then
        return 0
    fi
    kill "$pid" 2>/dev/null
    wait_until_dead "$pid" || log WARN "Test qs $pid still running after ${STOP_TIMEOUT_SECONDS}s."
    log INFO "Stopped test qs $pid."
}

# The OpenCode server stops itself about 2 s after qs exits; kill it only if it is still there.
stop_server() {
    local qsPid="$1" pidFile serverPid
    pidFile="$(server_pid_file_of "$qsPid")"
    [[ -f "$pidFile" ]] || return 0
    serverPid="$(< "$pidFile")"
    if [[ ! "$serverPid" =~ ^[0-9]+$ ]]; then
        log WARN "Bad OpenCode server pid file: $pidFile"
        return 0
    fi
    if wait_until_dead "$serverPid"; then
        return 0
    fi
    if pid_runs "$serverPid" "opencode serve"; then
        kill "$serverPid" 2>/dev/null
        log WARN "Killed OpenCode server $serverPid still alive after ${STOP_TIMEOUT_SECONDS}s."
    fi
}

stop_test_shell() {
    local name="$1" pid
    if ! pid="$(read_qs_pid "$name")"; then
        return 0
    fi
    stop_qs "$pid" "$(shell_copy_of "$name")"
    stop_server "$pid"
}

start_nested_if_missing() {
    local name="$1"
    if [[ -n "$(nested_env_file "$name")" ]]; then
        return 0
    fi
    "$NESTED" start "$name" >/dev/null
}

cmd_start() {
    local name="$1" nestedCreated=false
    shift
    parse_start_args "$@" || return 2
    check_start_inputs || return 1
    if [[ -z "$(nested_env_file "$name")" ]]; then
        nestedCreated=true
    fi
    start_nested_if_missing "$name" || return 1
    if ! launch_test_shell "$name"; then
        log ERROR "Test shell '$name' did not become ready within ${READY_TIMEOUT_SECONDS}s, or exited."
        log_errors "$name" >&2
        stop_test_shell "$name"
        if [[ "$nestedCreated" == true ]]; then
            "$NESTED" stop "$name" >/dev/null
        fi
        return 1
    fi
    log_errors "$name" >&2
    log INFO "Test shell '$name' ready."
}

cmd_ipc() {
    local name="$1" pid
    shift
    load_nested_env "$name" || return 1
    if ! pid="$(read_qs_pid "$name")"; then
        log ERROR "No test shell '$name' running; run start first."
        return 1
    fi
    qs ipc --pid "$pid" call "$@"
}

cmd_shot() {
    local name="$1" out
    out="${2:-$(shot_file_of "$name")}"
    load_nested_env "$name" || return 1
    grim -o "$OUTPUT_NAME" "$out" >&2 || return 1
    echo "$out"
}

cmd_log() {
    log_errors "$1"
}

cmd_stop() {
    local name="$1"
    stop_test_shell "$name"
    "$NESTED" stop "$name" >/dev/null
    rm -rf "$(state_dir "$name")"
    log INFO "Test shell '$name' stopped; state dir removed."
}

run_timed() {
    local command="$1" started ended status
    shift
    started="$(now_us)"
    "cmd_$command" "$@"
    status=$?
    ended="$(now_us)"
    log INFO "$command took $(( (ended - started) / 1000 )) ms."
    return "$status"
}

# ============================
# Entry point
# ============================
main() {
    local command="${1:-}" name="${2:-}"
    case "$command" in
        start|ipc|shot|log|stop) ;;
        *)
            usage
            return 2
            ;;
    esac
    if [[ ! "$name" =~ $NAME_PATTERN ]]; then
        log ERROR "Instance name must match $NAME_PATTERN: $name"
        return 2
    fi
    if [[ -z "${XDG_RUNTIME_DIR:-}" ]]; then
        log ERROR "XDG_RUNTIME_DIR is not set."
        return 1
    fi
    shift 2
    run_timed "$command" "$name" "$@"
}

main "$@"
