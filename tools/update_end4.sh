#!/bin/bash

# Lists upstream commits that are not in this repo yet. Changes nothing.
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../lib/init.sh"

if ! command -v git &>/dev/null || ! command -v jq &>/dev/null; then
    _log ERROR "git and jq are required."
    exit 1
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

# Prints the new commits of one source that touch its mapped paths.
list_source() {
    local index="$1" name url branch pinned dir head
    name=$(jq -r ".sources[$index].name" "$UPSTREAM_FILE")
    url=$(jq -r ".sources[$index].url" "$UPSTREAM_FILE")
    branch=$(jq -r ".sources[$index].branch" "$UPSTREAM_FILE")
    pinned=$(jq -r ".sources[$index].pinned" "$UPSTREAM_FILE")
    dir="$TMP_DIR/$index"

    if ! git clone -q --filter=blob:none --no-checkout "$url" "$dir" 2>/dev/null; then
        echo "$name: cannot reach $url"
        return
    fi
    head=$(git -C "$dir" rev-parse "origin/$branch" 2>/dev/null)
    if [ -z "$head" ]; then
        echo "$name: branch $branch not found"
        return
    fi
    if [ "$head" = "$pinned" ]; then
        echo "$name: up to date"
        return
    fi

    local paths=()
    local from
    while IFS= read -r from; do
        paths+=("${from:-.}")
    done < <(jq -r ".sources[$index].map[].from" "$UPSTREAM_FILE")

    local log
    if ! log=$(git -C "$dir" log --no-merges --oneline "$pinned..$head" -- "${paths[@]}" 2>/dev/null); then
        echo "$name: behind (pinned commit ${pinned:0:7} not found upstream)"
        return
    fi
    local total
    total=$(grep -c . <<<"$log")
    if [ "$total" -eq 0 ]; then
        echo "$name: up to date (no commits in mapped paths)"
        return
    fi
    echo "$name: $total new commit(s)"
    sed 's/^/  /' <<<"$log"
}

count=$(jq '.sources | length' "$UPSTREAM_FILE")
for ((i = 0; i < count; i++)); do
    list_source "$i"
done
