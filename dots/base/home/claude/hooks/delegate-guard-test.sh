#!/usr/bin/env bash
# Feeds JSON events to delegate-guard.py and checks stdout and exit code per case.
set -u

# ============================
# Config
# ============================

LIMIT=8
HOOK_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
HOOK="$HOOK_DIR/delegate-guard.py"
DENY_MARKER='"permissionDecision": "deny"'
CASES=(
    case_limit_calls_pass_next_denied
    case_call_after_limit_denied
    case_new_prompt_resets
    case_agent_report_prompt_keeps_count
    case_subagent_calls_never_count
    case_agent_start_resets_count
    case_send_message_resets_count
    case_agent_start_keeps_own_work
    case_own_work_lifts_limit
    case_own_work_first_lifts_limit
    case_new_prompt_restores_limit
    case_old_state_file_still_counts
    case_own_work_short_reason_counts
    case_ask_user_question_never_counts
    case_plan_file_never_counts
    case_invalid_json_silent
    case_parallel_reads_stop_at_limit
    case_two_sessions_independent
    case_state_file_named_by_sha256
    case_own_work_reason_stripped_before_length
    case_own_work_trailing_newline_accepted
    case_own_work_second_command_counts
    case_missing_session_id_silent
)

# ============================
# State
# ============================

ROOT=""
CASE_DIR=""
CASE_FAILS=0
FAILED=0
CASE_TIMES=()
HOOK_OUT=""
HOOK_RC=0

# ============================
# Helpers
# ============================

now_ms() {
    date +%s%3N
}

fail() {
    CASE_FAILS=$((CASE_FAILS + 1))
    echo "  detail: $*"
}

pre_tool() {
    local agent_field=""
    if [ -n "${4:-}" ]; then
        agent_field=", \"agent_id\": \"$4\""
    fi
    printf '{"hook_event_name": "PreToolUse", "session_id": "%s", "tool_name": "%s", "tool_input": %s%s}' \
        "$1" "$2" "$3" "$agent_field"
}

prompt_event() {
    printf '{"hook_event_name": "UserPromptSubmit", "session_id": "%s", "prompt": "%s"}' "$1" "$2"
}

hook_call() {
    HOOK_OUT=$(printf '%s' "$1" | python3 "$HOOK" 2>"$ROOT/stderr.txt")
    HOOK_RC=$?
    if [ -s "$ROOT/stderr.txt" ]; then
        fail "hook wrote to stderr: $(cat "$ROOT/stderr.txt")"
    fi
}

read_call() {
    hook_call "$(pre_tool "$1" Read '{"file_path": "notes.txt"}')"
}

agent_call() {
    hook_call "$(pre_tool "$1" "${2:-Agent}" '{"prompt": "gather the facts"}')"
}

own_work_call() {
    hook_call "$(pre_tool "$1" Bash "{\"command\": \"$2\"}")"
}

prompt_call() {
    hook_call "$(prompt_event "$1" "$2")"
}

own_work_lifts_limit() {
    local i
    own_work_call "$1" ': own-work checking the config file'
    expect_output "own-work" '{"systemMessage": "Doing this myself: checking the config file"}'
    for i in $(seq 1 $((LIMIT + 1))); do
        read_call "$1"
        expect_silent "call $i after own-work"
    done
}

expect_silent() {
    if [ "$HOOK_RC" -ne 0 ] || [ -n "$HOOK_OUT" ]; then
        fail "$1: expected silent exit 0, got rc=$HOOK_RC out=$HOOK_OUT"
    fi
}

expect_deny() {
    if [ "$HOOK_RC" -ne 0 ] || [[ "$HOOK_OUT" != *"$DENY_MARKER"* ]]; then
        fail "$1: expected deny, got rc=$HOOK_RC out=$HOOK_OUT"
    fi
}

expect_output() {
    if [ "$HOOK_RC" -ne 0 ] || [ "$HOOK_OUT" != "$2" ]; then
        fail "$1: expected '$2', got rc=$HOOK_RC out=$HOOK_OUT"
    fi
}

run_case() {
    local name=$1
    local started ended
    CASE_DIR=$(mktemp -d "$ROOT/case.XXXXXX")
    export DELEGATE_GUARD_DIR="$CASE_DIR"
    CASE_FAILS=0
    started=$(now_ms)
    "$name"
    ended=$(now_ms)
    record_result "$name" $((ended - started))
}

record_result() {
    local name=$1
    local ms=$2
    if [ "$CASE_FAILS" -eq 0 ]; then
        echo "PASS $name (${ms} ms)"
    else
        echo "FAIL $name (${ms} ms)"
        FAILED=$((FAILED + 1))
    fi
    CASE_TIMES+=("$ms $name")
}

print_timing() {
    local total_ms=$1
    echo "total: ${total_ms} ms for ${#CASES[@]} cases"
    echo "slowest:"
    printf '%s\n' "${CASE_TIMES[@]}" | sort -rn | head -3 | sed 's/^/  /'
}

# ============================
# Cases
# ============================

case_limit_calls_pass_next_denied() {
    local i
    for i in $(seq 1 "$LIMIT"); do
        read_call s1
        expect_silent "call $i"
    done
    read_call s1
    expect_deny "call after limit"
}

case_call_after_limit_denied() {
    local i
    for i in $(seq 1 "$LIMIT"); do
        read_call s1
    done
    read_call s1
    read_call s1
    expect_deny "call after limit"
}

case_new_prompt_resets() {
    local i
    for i in $(seq 1 "$LIMIT"); do
        read_call s1
    done
    prompt_call s1 "fix the bug"
    expect_silent "user prompt"
    read_call s1
    expect_silent "call after reset"
}

case_agent_report_prompt_keeps_count() {
    local i
    for i in $(seq 1 "$LIMIT"); do
        read_call s1
    done
    prompt_call s1 "<task-notification> gather finished"
    expect_silent "agent report prompt"
    read_call s1
    expect_deny "call after limit after agent report"
}

case_subagent_calls_never_count() {
    local i
    for i in $(seq 1 $((LIMIT + 1))); do
        hook_call "$(pre_tool s1 Read '{"file_path": "notes.txt"}' sub-1)"
        expect_silent "subagent call $i"
    done
    for i in $(seq 1 "$LIMIT"); do
        read_call s1
        expect_silent "own call $i"
    done
    read_call s1
    expect_deny "own call after limit"
}

case_agent_start_resets_count() {
    local i
    for i in $(seq 1 "$LIMIT"); do
        read_call s1
    done
    agent_call s1
    expect_silent "Agent start"
    for i in $(seq 1 "$LIMIT"); do
        read_call s1
        expect_silent "call $i after Agent start"
    done
    read_call s1
    expect_deny "call after limit after Agent start"
}

case_send_message_resets_count() {
    local i
    for i in $(seq 1 "$LIMIT"); do
        read_call s1
    done
    agent_call s1 SendMessage
    expect_silent "SendMessage"
    for i in $(seq 1 "$LIMIT"); do
        read_call s1
        expect_silent "call $i after SendMessage"
    done
    read_call s1
    expect_deny "call after limit after SendMessage"
}

case_agent_start_keeps_own_work() {
    local i
    own_work_call s1 ': own-work checking the config file'
    expect_output "own-work" '{"systemMessage": "Doing this myself: checking the config file"}'
    agent_call s1
    expect_silent "Agent start"
    for i in $(seq 1 $((LIMIT + 1))); do
        read_call s1
        expect_silent "call $i after own-work and Agent start"
    done
}

case_own_work_lifts_limit() {
    local i
    for i in $(seq 1 "$LIMIT"); do
        read_call s1
    done
    read_call s1
    expect_deny "call after limit before own-work"
    own_work_lifts_limit s1
}

case_own_work_first_lifts_limit() {
    own_work_lifts_limit s1
}

case_new_prompt_restores_limit() {
    local i
    own_work_lifts_limit s1
    prompt_call s1 "fix the bug"
    expect_silent "user prompt"
    for i in $(seq 1 "$LIMIT"); do
        read_call s1
        expect_silent "call $i after new prompt"
    done
    read_call s1
    expect_deny "call after limit after new prompt"
}

case_old_state_file_still_counts() {
    local expected
    expected=$(printf '%s' 's1' | sha256sum | cut -d' ' -f1)
    printf '%s' "{\"calls\": $LIMIT, \"unlocked\": false}" >"$CASE_DIR/$expected.json"
    read_call s1
    expect_deny "old state file at limit"
}

case_own_work_short_reason_counts() {
    local i
    for i in $(seq 1 "$LIMIT"); do
        own_work_call s1 ': own-work short'
        expect_silent "short own-work $i"
    done
    read_call s1
    expect_deny "call after limit after short own-work"
}

case_ask_user_question_never_counts() {
    local i
    for i in $(seq 1 $((LIMIT + 1))); do
        hook_call "$(pre_tool s1 AskUserQuestion '{"questions": []}')"
        expect_silent "AskUserQuestion $i"
    done
    for i in $(seq 1 "$LIMIT"); do
        read_call s1
        expect_silent "own call $i"
    done
    read_call s1
    expect_deny "own call after limit"
}

case_plan_file_never_counts() {
    local i
    local plan_path="$HOME/.claude/plans/plan.md"
    for i in $(seq 1 $((LIMIT + 1))); do
        hook_call "$(pre_tool s1 Read "{\"file_path\": \"$plan_path\"}")"
        expect_silent "plan file read $i"
    done
    for i in $(seq 1 "$LIMIT"); do
        read_call s1
        expect_silent "own call $i"
    done
    read_call s1
    expect_deny "own call after limit after plan reads"
}

case_invalid_json_silent() {
    hook_call 'this is not json'
    expect_silent "invalid JSON"
}

case_parallel_reads_stop_at_limit() {
    local i allowed=0 denied=0 total=$((LIMIT + 7))
    for i in $(seq 1 "$total"); do
        (
            pre_tool s1 Read '{"file_path": "notes.txt"}' | python3 "$HOOK" >"$ROOT/par.$i" 2>"$ROOT/par.err.$i"
            echo $? >"$ROOT/par.rc.$i"
        ) &
    done
    wait
    for i in $(seq 1 "$total"); do
        if [ -s "$ROOT/par.err.$i" ] || [ "$(cat "$ROOT/par.rc.$i")" -ne 0 ]; then
            fail "parallel call $i: hook failed"
        fi
        if grep -q "$DENY_MARKER" "$ROOT/par.$i"; then
            denied=$((denied + 1))
        elif [ ! -s "$ROOT/par.$i" ]; then
            allowed=$((allowed + 1))
        fi
    done
    if [ "$allowed" -ne "$LIMIT" ] || [ "$denied" -ne 7 ]; then
        fail "parallel reads: expected $LIMIT allowed and 7 denied, got $allowed allowed and $denied denied"
    fi
}

case_two_sessions_independent() {
    local i
    for i in $(seq 1 "$LIMIT"); do
        read_call sess-a
    done
    read_call sess-a
    expect_deny "session a call after limit"
    read_call sess-b
    expect_silent "session b first call"
}

case_state_file_named_by_sha256() {
    local i expected
    for i in $(seq 1 "$LIMIT"); do
        read_call "a/b"
        expect_silent "a/b call $i"
    done
    expected=$(printf '%s' 'a/b' | sha256sum | cut -d' ' -f1)
    if [ ! -f "$CASE_DIR/$expected.json" ]; then
        fail "state file $expected.json missing"
    fi
    read_call "a_b"
    expect_silent "a_b does not share a/b count"
}

case_own_work_reason_stripped_before_length() {
    local i
    own_work_call s1 ': own-work tiny        '
    expect_silent "own-work with 4-char stripped reason"
    for i in $(seq 2 "$LIMIT"); do
        read_call s1
        expect_silent "call $i after counted own-work"
    done
    read_call s1
    expect_deny "call after limit after counted own-work"
}

case_own_work_trailing_newline_accepted() {
    own_work_call s1 ': own-work checking the config file\n'
    expect_output "own-work with trailing newline" '{"systemMessage": "Doing this myself: checking the config file"}'
}

case_own_work_second_command_counts() {
    local i
    own_work_call s1 ': own-work checking the config file\nls'
    expect_silent "own-work with a second command"
    for i in $(seq 2 "$LIMIT"); do
        read_call s1
        expect_silent "call $i after counted own-work"
    done
    read_call s1
    expect_deny "call after limit after counted own-work"
}

case_missing_session_id_silent() {
    local input
    for input in \
        '{"hook_event_name": "PreToolUse", "tool_name": "Read", "tool_input": {}}' \
        '{"hook_event_name": "PreToolUse", "session_id": "", "tool_name": "Read", "tool_input": {}}' \
        '{"hook_event_name": "PreToolUse", "session_id": 7, "tool_name": "Read", "tool_input": {}}'; do
        hook_call "$input"
        expect_silent "session_id variant"
    done
}

# ============================
# Entry point
# ============================

main() {
    local started total_ms name
    ROOT=$(mktemp -d)
    trap 'rm -rf "$ROOT"' EXIT
    started=$(now_ms)
    for name in "${CASES[@]}"; do
        run_case "$name"
    done
    total_ms=$(( $(now_ms) - started ))
    echo "passed: $(( ${#CASES[@]} - FAILED )) of ${#CASES[@]}"
    print_timing "$total_ms"
    [ "$FAILED" -eq 0 ]
}

main "$@"
