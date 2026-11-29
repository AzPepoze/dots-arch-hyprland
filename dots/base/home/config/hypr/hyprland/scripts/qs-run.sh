#!/usr/bin/env bash
# Runs quickshell in the foreground (no exec) so the exit status can be logged.

KEEP_RUNS=10
LOG_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/quickshell-dots"
CRASH_DIR="$HOME/.cache/quickshell/crashes"
QS_CONFIG=""
LOG_FILE=""

color_for() {
    case "$1" in
        INFO) printf '\033[0;34m' ;;
        WARN) printf '\033[0;33m' ;;
        ERROR) printf '\033[0;31m' ;;
    esac
}

log() {
    local level="$1"; shift
    local line
    line="$(LC_ALL=C date +%Y-%m-%dT%H:%M:%S) [$level] [qs-run] $*"
    if [[ -t 2 && -z "${NO_COLOR:-}" ]]; then
        printf '%s%s\033[0m\n' "$(color_for "$level")" "$line" >&2
    else
        printf '%s\n' "$line" >&2
    fi
    if [[ -n "$LOG_FILE" ]]; then
        printf '%s\n' "$line" >>"$LOG_FILE"
    fi
}

log_lines() {
    local level="$1" label="$2" line
    while IFS= read -r line; do
        log "$level" "$label: $line"
    done
}

prune_old_logs() {
    local -a runs
    shopt -s nullglob
    runs=("$LOG_DIR"/qs-*.log)
    shopt -u nullglob
    local excess=$(( ${#runs[@]} - KEEP_RUNS )) i
    for (( i = 0; i < excess; i++ )); do
        rm -f -- "${runs[i]}"
    done
}

setup_log() {
    if ! mkdir -p "$LOG_DIR" 2>/dev/null; then
        log WARN "log dir $LOG_DIR is not writable, logging to stderr only"
        return
    fi
    local name="qs-$(LC_ALL=C date +%Y%m%d-%H%M%S).log"
    if ! touch "$LOG_DIR/$name" 2>/dev/null; then
        log WARN "cannot create $LOG_DIR/$name, logging to stderr only"
        return
    fi
    LOG_FILE="$LOG_DIR/$name"
    ln -sfn "$name" "$LOG_DIR/latest.log" 2>/dev/null
    prune_old_logs
}

log_start() {
    local qs_version packages
    qs_version="$(timeout 10 qs --version 2>&1 | head -n 1)"
    log INFO "start config=$QS_CONFIG qs=\"${qs_version:-unknown}\""
    if command -v pacman >/dev/null 2>&1; then
        packages="$(timeout 10 pacman -Q quickshell qt6-base qt6-declarative 2>&1 | paste -sd ';' -)"
        log INFO "packages: $packages"
    fi
    if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
        log INFO "hyprland instance: $HYPRLAND_INSTANCE_SIGNATURE"
    fi
}

run_qs() {
    qs -c "$QS_CONFIG" "$@" 2>&1 | tee -a "${LOG_FILE:-/dev/null}"
    return "${PIPESTATUS[0]}"
}

signal_name() {
    local name
    if name="$(kill -l "$1" 2>/dev/null)"; then
        printf 'SIG%s' "$name"
    else
        printf 'UNKNOWN'
    fi
}

log_crash_details() {
    if command -v coredumpctl >/dev/null 2>&1; then
        timeout 10 coredumpctl list quickshell --no-pager 2>&1 | tail -n 3 | log_lines ERROR "coredump"
        timeout 10 coredumpctl info quickshell --no-pager 2>&1 | head -n 60 | log_lines ERROR "coredump"
    fi
    [[ -d "$CRASH_DIR" ]] || return 0
    local newest
    newest="$(ls -1td -- "$CRASH_DIR"/*/ 2>/dev/null | head -n 1)"
    [[ -n "$newest" ]] || return 0
    newest="${newest%/}"
    log ERROR "newest crash dir: $newest"
    local file
    while IFS= read -r file; do
        head -n 40 -- "$file" | log_lines ERROR "$(basename "$file")"
    done < <(find "$newest" -maxdepth 1 -type f \( -name 'log.qslog.log' -o -name '*.txt' -o -name '*meta*' \) 2>/dev/null)
}

report_exit() {
    local code="$1" name
    log INFO "exit code $code"
    if (( code > 128 )); then
        name="$(signal_name $(( code - 128 )))"
        log INFO "signal $name"
    fi
    case "$code" in
        0) log INFO "exited normally" ;;
        129|130|143) log INFO "terminated by signal $name (expected)" ;;
        *)
            log ERROR "CRASH suspected"
            log_crash_details
            ;;
    esac
}

main() {
    if (( $# < 1 )); then
        echo "usage: qs-run.sh <config-name> [qs args...]" >&2
        exit 2
    fi
    QS_CONFIG="$1"; shift
    setup_log
    log_start
    if ! command -v qs >/dev/null 2>&1; then
        log ERROR "qs not found in PATH"
        exit 127
    fi
    local code
    run_qs "$@"
    code=$?
    report_exit "$code"
    exit "$code"
}

main "$@"
