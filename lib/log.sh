#!/bin/bash
# Colored output helpers. Colors only when stderr is a terminal and NO_COLOR is unset.

if [[ -t 2 && -z "${NO_COLOR:-}" ]]; then
    _C_RED=$'\033[0;31m'
    _C_GREEN=$'\033[0;32m'
    _C_YELLOW=$'\033[0;33m'
    _C_BLUE=$'\033[0;34m'
    _C_RESET=$'\033[0m'
else
    _C_RED=""
    _C_GREEN=""
    _C_YELLOW=""
    _C_BLUE=""
    _C_RESET=""
fi

# Usage: _log LEVEL MESSAGE...   (LEVEL: INFO, SUCCESS, WARN, ERROR)
_log() {
    local level="$1"; shift
    local msg="$*"

    case "$level" in
        INFO) echo "${_C_BLUE}[INFO]${_C_RESET} $msg" ;;
        SUCCESS) echo "${_C_GREEN}[SUCCESS]${_C_RESET} $msg" ;;
        WARN) echo "${_C_YELLOW}[WARN]${_C_RESET} $msg" ;;
        ERROR) echo "${_C_RED}[ERROR]${_C_RESET} $msg" >&2 ;;
        *) echo "$msg" ;;
    esac
}

# Usage: _header TITLE   (prints a boxed section title)
_header() {
    local title="$1"
    echo
    echo "============================================================="
    echo " $title"
    echo "============================================================="
}
