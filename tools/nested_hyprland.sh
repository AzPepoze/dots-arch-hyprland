#!/usr/bin/env bash
# Runs a hidden nested Hyprland for testing the shell without touching the live session.
# Usage: nested_hyprland.sh start [name] | stop [name] | env [name]
#   start: prints the env file path; `source` it before any qs, grim or hyprctl command.
#   Each name is its own nested Hyprland, so parallel agents pass different names.

# ============================
# Config
# ============================
STATE_ROOT="${XDG_RUNTIME_DIR:-/tmp}/dots-nested-hyprland"
DEFAULT_NAME="default"
NAME_PATTERN="^[A-Za-z0-9_-]+$"
OUTPUT_NAME="QSTEST"
HIDE_WORKSPACE="special:qstest"
HIDE_RULE_PREFIX="dots-nested-hyprland"
NESTED_WINDOW_CLASS="^aquamarine$"
NESTED_WINDOW_TITLE="^aquamarine - .*$"
START_TIMEOUT_SECONDS=15
OUTPUT_TIMEOUT_SECONDS=5

# ============================
# Helpers
# ============================
log() {
    printf '%s [%s] %s\n' "$(date +%T)" "$1" "$2" >&2
}

state_dir() {
    printf '%s/%s' "$STATE_ROOT" "$1"
}

env_file() {
    printf '%s/env.sh' "$(state_dir "$1")"
}

pid_file() {
    printf '%s/pid' "$(state_dir "$1")"
}

is_running() {
    local file
    file="$(pid_file "$1")"
    [[ -f "$file" ]] && kill -0 "$(cat "$file")" 2>/dev/null
}

instance_field() {
    hyprctl instances -j | jq -r --arg sig "$1" --arg field "$2" \
        '.[] | select(.instance == $sig) | .[$field] // empty'
}

nested_signature_of_pid() {
    hyprctl instances -j | jq -r --argjson pid "$1" '.[] | select(.pid == $pid) | .instance // empty'
}

# The live session is the oldest Hyprland instance that no state dir owns.
live_field() {
    local nested
    nested="$(cat "$STATE_ROOT"/*/pid 2>/dev/null | jq -R -s -c 'split("\n") | map(select(length > 0) | tonumber)')"
    hyprctl instances -j | jq -r --argjson nested "$nested" --arg field "$1" \
        '[.[] | select(.pid | IN($nested[]) | not)] | sort_by(.time) | .[0][$field] // empty'
}

output_names() {
    hyprctl -i "$1" monitors -j | jq -r '.[].name'
}

wait_for_nested() {
    local pid="$1"
    local waited=0
    local signature
    while (( waited < START_TIMEOUT_SECONDS )); do
        kill -0 "$pid" 2>/dev/null || return 1
        signature="$(nested_signature_of_pid "$pid")"
        if [[ -n "$signature" ]] && hyprctl -i "$signature" monitors -j >/dev/null 2>&1; then
            echo "$signature"
            return 0
        fi
        sleep 1
        waited=$((waited + 1))
    done
    return 1
}

wait_for_output() {
    local signature="$1"
    local waited=0
    while (( waited < OUTPUT_TIMEOUT_SECONDS )); do
        if output_names "$signature" | grep -qx "$OUTPUT_NAME"; then
            return 0
        fi
        sleep 1
        waited=$((waited + 1))
    done
    return 1
}

add_hide_rule() {
    local name="$1"
    local live_signature="$2"
    hyprctl -i "$live_signature" eval "hl.window_rule({ name = \"$HIDE_RULE_PREFIX-$name\", match = { class = \"$NESTED_WINDOW_CLASS\", title = \"$NESTED_WINDOW_TITLE\" }, workspace = \"$HIDE_WORKSPACE silent\", no_initial_focus = true })" >/dev/null
}

hide_nested_window() {
    local live_signature="$1"
    local pid="$2"
    local address
    address="$(hyprctl -i "$live_signature" clients -j | jq -r --argjson pid "$pid" '.[] | select(.pid == $pid) | .address' | head -1)"
    [[ -z "$address" ]] && return 1
    hyprctl -i "$live_signature" dispatch "hl.dsp.window.move({ workspace = \"$HIDE_WORKSPACE\", follow = false, window = \"address:$address\" })" >/dev/null
}

disable_output() {
    local signature="$1"
    local output="$2"
    [[ -z "$output" ]] && return 1
    hyprctl -i "$signature" eval "hl.monitor({ output = \"$output\", disabled = true })" >/dev/null
}

prepare_state() {
    local name="$1"
    local live_signature="$2"
    mkdir -p "$(state_dir "$name")/config/hypr"
    : > "$(state_dir "$name")/config/hypr/hyprland.lua"
    add_hide_rule "$name" "$live_signature" || log WARN "Could not add the live window rule; the window may flash."
}

launch_nested() {
    local name="$1"
    local live_display="$2"
    local dir
    dir="$(state_dir "$name")"
    env -u HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY="$live_display" XDG_CONFIG_HOME="$dir/config" \
        Hyprland --config "$dir/config/hypr/hyprland.lua" > "$dir/hyprland.log" 2>&1 &
    echo $! > "$(pid_file "$name")"
}

write_env_file() {
    local name="$1"
    local signature="$2"
    local display="$3"
    cat > "$(env_file "$name")" <<EOF
# Targets the hidden nested Hyprland "$name", never the live session.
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
    local name="$1"
    if is_running "$name"; then
        echo "$(env_file "$name")"
        return 0
    fi

    local live_signature live_display
    live_signature="$(live_field instance)"
    live_display="$(live_field wl_socket)"
    if [[ -z "$live_signature" || -z "$live_display" ]]; then
        log ERROR "No live Hyprland session found; refusing to start."
        return 1
    fi

    prepare_state "$name" "$live_signature"
    launch_nested "$name" "$live_display"
    local pid
    pid="$(cat "$(pid_file "$name")")"

    local signature
    if ! signature="$(wait_for_nested "$pid")"; then
        log ERROR "Nested Hyprland '$name' did not start. See $(state_dir "$name")/hyprland.log"
        stop_nested "$name"
        return 1
    fi

    local window_output create_message
    window_output="$(output_names "$signature" | head -1)"
    create_message="$(hyprctl -i "$signature" output create headless "$OUTPUT_NAME" 2>&1)"
    if ! wait_for_output "$signature"; then
        log ERROR "Output $OUTPUT_NAME missing in '$name' after ${OUTPUT_TIMEOUT_SECONDS}s: $create_message"
        stop_nested "$name"
        return 1
    fi

    disable_output "$signature" "$window_output" || log WARN "Could not disable the nested window output."
    sleep 1
    hide_nested_window "$live_signature" "$pid" || log WARN "Could not hide the nested window."

    local display
    display="$(instance_field "$signature" wl_socket)"
    write_env_file "$name" "$signature" "$display"
    log INFO "Nested Hyprland '$name' ready on $display, output $OUTPUT_NAME."
    echo "$(env_file "$name")"
}

stop_nested() {
    local name="$1"
    local file
    file="$(pid_file "$name")"
    if [[ ! -f "$file" ]]; then
        log INFO "Nested Hyprland '$name' is not running."
        return 0
    fi
    kill "$(cat "$file")" 2>/dev/null
    rm -f "$file" "$(env_file "$name")"
    log INFO "Nested Hyprland '$name' stopped."
}

# ============================
# Entry point
# ============================
usage() {
    echo "Usage: $0 start [name] | stop [name] | env [name]" >&2
}

main() {
    local command="${1:-}"
    local name="${2:-$DEFAULT_NAME}"
    if [[ ! "$command" =~ ^(start|stop|env)$ ]]; then
        usage
        return 2
    fi
    if [[ ! "$name" =~ $NAME_PATTERN ]]; then
        log ERROR "Instance name must match $NAME_PATTERN: $name"
        return 2
    fi
    case "$command" in
        start) start_nested "$name" ;;
        stop) stop_nested "$name" ;;
        env) is_running "$name" && echo "$(env_file "$name")" ;;
    esac
}

main "$@"
