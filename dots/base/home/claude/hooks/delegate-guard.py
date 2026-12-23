#!/usr/bin/env python3
import fcntl
import hashlib
import json
import os
import re
import sys

# ============================
# Config
# ============================

OWN_CALL_LIMIT = 3
OWN_WORK_EXTRA_CALLS = 3
COUNTED_TOOLS = ("Bash", "Read", "Edit", "Write", "NotebookEdit", "Grep", "Glob")
AGENT_START_TOOLS = ("Agent", "Task", "SendMessage")
OWN_WORK_TOOL = "Bash"
OWN_WORK_PATTERN = re.compile(r"^\s*:\s+own-work\s+(.+)$")
OWN_WORK_MIN_REASON = 10
OWN_WORK_MESSAGE = "Doing this myself: {reason}"
AGENT_REPORT_MARKERS = ("<task-notification>", "<agent-message", "[SYSTEM NOTIFICATION")
DENY_REASON = (
    "3 own calls on this request and no agent started. Hand the rest to an agent "
    "(gather, implement, verify). Only for a Small task or work that is yours by rule: "
    "run `: own-work <reason>` in Bash first; it works once per user message and gives 3 more calls."
)
DENY_REASON_OWN_WORK_USED = (
    "own-work is used up for this user message. Start an agent (gather, implement, verify) for the rest."
)
STATE_DIR_ENV = "DELEGATE_GUARD_DIR"
RUNTIME_DIR_ENV = "XDG_RUNTIME_DIR"
FALLBACK_RUNTIME_DIR = "/tmp"
STATE_DIR_NAME = "claude-delegate-guard"
STATE_DIR_MODE = 0o700
STATE_FILE_MODE = 0o600

# ============================
# State
# ============================


def fresh_state():
    return {"calls": 0, "unlocked": False, "own_work_used": False}


def state_dir():
    configured = os.environ.get(STATE_DIR_ENV)
    if configured:
        return configured
    runtime_dir = os.environ.get(RUNTIME_DIR_ENV) or FALLBACK_RUNTIME_DIR
    return os.path.join(runtime_dir, STATE_DIR_NAME)


def state_file_path(session_id):
    digest = hashlib.sha256(session_id.encode("utf-8")).hexdigest()
    return os.path.join(state_dir(), digest + ".json")


def is_valid_state(data):
    if not isinstance(data, dict):
        return False
    return (
        isinstance(data.get("calls"), int)
        and isinstance(data.get("unlocked"), bool)
        and isinstance(data.get("own_work_used"), bool)
    )


def parse_state(raw):
    if raw.strip() == "":
        return fresh_state()
    loaded = json.loads(raw)
    if not isinstance(loaded, dict):
        raise ValueError("state file has the wrong shape")
    data = {**fresh_state(), **loaded}
    if not is_valid_state(data):
        raise ValueError("state file has the wrong shape")
    return data


def save_state(handle, state):
    handle.seek(0)
    handle.truncate()
    handle.write(json.dumps(state))
    handle.flush()


def transact(session_id, decide):
    path = state_file_path(session_id)
    os.makedirs(os.path.dirname(path), mode=STATE_DIR_MODE, exist_ok=True)
    fd = os.open(path, os.O_RDWR | os.O_CREAT, STATE_FILE_MODE)
    with os.fdopen(fd, "r+") as handle:
        fcntl.flock(handle.fileno(), fcntl.LOCK_EX)
        state = parse_state(handle.read())
        new_state, output = decide(state)
        if new_state != state:
            save_state(handle, new_state)
    return output

# ============================
# Helpers
# ============================


def is_agent_report(prompt):
    return any(marker in prompt for marker in AGENT_REPORT_MARKERS)


def own_work_reason(tool_input):
    if not isinstance(tool_input, dict):
        return None
    command = tool_input.get("command")
    if not isinstance(command, str) or "\n" in command:
        return None
    match = OWN_WORK_PATTERN.match(command)
    if match is None:
        return None
    reason = match.group(1).strip()
    if len(reason) < OWN_WORK_MIN_REASON:
        return None
    return reason


def system_message(text):
    return json.dumps({"systemMessage": text})


def deny_output(reason):
    return json.dumps(
        {
            "hookSpecificOutput": {
                "hookEventName": "PreToolUse",
                "permissionDecision": "deny",
                "permissionDecisionReason": reason,
            }
        }
    )

# ============================
# Guard rules
# ============================


def reset_state(state):
    return fresh_state(), None


def unlock(output):
    def decide(state):
        return {**state, "unlocked": True}, output

    return decide


def call_limit(state):
    if state["own_work_used"]:
        return OWN_CALL_LIMIT + OWN_WORK_EXTRA_CALLS
    return OWN_CALL_LIMIT


def deny_reason(state):
    if state["own_work_used"]:
        return DENY_REASON_OWN_WORK_USED
    return DENY_REASON


def count_own_call(state):
    if state["unlocked"]:
        return state, None
    if state["calls"] >= call_limit(state):
        return state, deny_output(deny_reason(state))
    return {**state, "calls": state["calls"] + 1}, None


def use_own_work(message):
    def decide(state):
        if state["own_work_used"]:
            return count_own_call(state)
        return {**state, "own_work_used": True}, message

    return decide


def handle_prompt(session_id, payload):
    prompt = payload.get("prompt")
    if not isinstance(prompt, str):
        raise ValueError("prompt is not a string")
    if is_agent_report(prompt):
        return None
    return transact(session_id, reset_state)


def handle_tool_call(session_id, payload):
    if payload.get("agent_id"):
        return None
    tool_name = payload.get("tool_name")
    if tool_name in AGENT_START_TOOLS:
        return transact(session_id, unlock(None))
    if tool_name == OWN_WORK_TOOL:
        reason = own_work_reason(payload.get("tool_input"))
        if reason is not None:
            message = system_message(OWN_WORK_MESSAGE.format(reason=reason))
            return transact(session_id, use_own_work(message))
    if tool_name in COUNTED_TOOLS:
        return transact(session_id, count_own_call)
    return None


def handle_event(session_id, payload):
    event = payload.get("hook_event_name")
    if event == "UserPromptSubmit":
        return handle_prompt(session_id, payload)
    if event == "PreToolUse":
        return handle_tool_call(session_id, payload)
    return None

# ============================
# Entry point
# ============================


def read_payload(raw):
    payload = json.loads(raw)
    if not isinstance(payload, dict):
        raise ValueError("payload is not an object")
    return payload


def session_id_of(payload):
    session_id = payload.get("session_id")
    if not isinstance(session_id, str) or session_id == "":
        raise ValueError("missing session_id")
    return session_id


def run_hook(raw):
    payload = read_payload(raw)
    return handle_event(session_id_of(payload), payload)


def main():
    try:
        output = run_hook(sys.stdin.read())
        if output is not None:
            print(output)
    except (OSError, ValueError):
        pass
    return 0


if __name__ == "__main__":
    sys.exit(main())
