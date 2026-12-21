#!/usr/bin/env bash
# Runs a hidden nested Hyprland for testing the shell without touching the live session.
# Usage: nested_hyprland.sh start | stop | env
#   start: prints the env file path; `source` it before any qs, grim or hyprctl command.

# ============================
# Config
# ============================
STATE_DIR="${XDG_RUNTIME_DIR:-/tmp}/dots-nested-hyprland"
ENV_FILE="$STATE_DIR/env.sh"
PID_FILE="$STATE_DIR/pid"
OUTPUT_NAME="QSTEST"
HIDE_WORKSPACE="special:qstest"
HIDE_RULE_NAME="dots-nested-hyprland"
NESTED_WINDOW_CLASS="^aquamarine$"
NESTED_WINDOW_TITLE="^aquamarine - .*$"
START_TIMEOUT_SECONDS=15

# ============================
# Helpers
# ============================
log() {
    printf '%s [%s] %s\n' "$(date +%T)" "$1" "$2" >&2
}

is_running() {
    [[ -f "$PID_FILE" ]] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null
}

newest_socket() {
    ls -t "$XDG_RUNTIME_DIR/hypr/" | head -1
}

wait_for_instance() {
    local before="$1"
    local waited=0
    while (( waited < START_TIMEOUT_SECONDS )); do
        local now
        now="$(newest_socket)"
        if [[ -n "$now" && "$now" != "$before" ]]; then
            echo "$now"
            return 0
        fi
        sleep 1
        waited=$((waited + 1))
    done
    return 1
}

add_hide_rule() {
    hyprctl eval "hl.window_rule({ name = \"$HIDE_RULE_NAME\", match = { class = \"$NESTED_WINDOW_CLASS\", title = \"$NESTED_WINDOW_TITLE\" }, workspace = \"$HIDE_WORKSPACE silent\", no_initial_focus = true })" >/dev/null
}

hide_nested_window() {
    local pid="$1"
    local address
    address="$(hyprctl clients -j | jq -r --argjson pid "$pid" '.[] | select(.pid == $pid) | .address' | head -1)"
    [[ -z "$address" ]] && return 1
    hyprctl dispatch "hl.dsp.window.move({ workspace = \"$HIDE_WORKSPACE\", follow = false, window = \"address:$address\" })" >/dev/null
}

write_env_file() {
    local signature="$1"
    local display="$2"
    cat > "$ENV_FILE" <<EOF
# Targets the hidden nested Hyprland, never the live session.
export WAYLAND_DISPLAY=$display
export HYPRLAND_INSTANCE_SIGNATURE=$signature
unset DISPLAY
# Screenshots: grim -o $OUTPUT_NAME out.png (only the headless output renders)
EOF
}

# ============================
# Main logic
# ============================
start_nested() {
    if is_running; then
        echo "$ENV_FILE"
        return 0
    fi
    mkdir -p "$STATE_DIR/config/hypr"
    : > "$STATE_DIR/config/hypr/hyprland.lua"
    add_hide_rule || log WARN "Could not add the live window rule; the window may flash."

    local before displays_before
    before="$(newest_socket)"
    displays_before="$(ls "$XDG_RUNTIME_DIR" | grep -E '^wayland-[0-9]+$')"

    env -u HYPRLAND_INSTANCE_SIGNATURE XDG_CONFIG_HOME="$STATE_DIR/config" \
        Hyprland --config "$STATE_DIR/config/hypr/hyprland.lua" > "$STATE_DIR/hyprland.log" 2>&1 &
    echo $! > "$PID_FILE"

    local signature
    if ! signature="$(wait_for_instance "$before")"; then
        log ERROR "Nested Hyprland did not start. See $STATE_DIR/hyprland.log"
        return 1
    fi
    local display
    display="$(comm -13 <(echo "$displays_before") <(ls "$XDG_RUNTIME_DIR" | grep -E '^wayland-[0-9]+$') | head -1)"

    sleep 1
    hide_nested_window "$(cat "$PID_FILE")" || log WARN "Could not hide the nested window."
    WAYLAND_DISPLAY="$display" HYPRLAND_INSTANCE_SIGNATURE="$signature" \
        hyprctl output create headless "$OUTPUT_NAME" >/dev/null

    write_env_file "$signature" "$display"
    log INFO "Nested Hyprland ready on $display, output $OUTPUT_NAME."
    echo "$ENV_FILE"
}

stop_nested() {
    if ! is_running; then
        log INFO "Nested Hyprland is not running."
        return 0
    fi
    kill "$(cat "$PID_FILE")"
    rm -f "$PID_FILE" "$ENV_FILE"
    log INFO "Nested Hyprland stopped."
}

# ============================
# Entry point
# ============================
main() {
    case "${1:-}" in
        start) start_nested ;;
        stop) stop_nested ;;
        env) is_running && echo "$ENV_FILE" ;;
        *) echo "Usage: $0 start | stop | env" >&2; return 2 ;;
    esac
}

main "$@"
