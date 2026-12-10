#!/bin/bash

# Lists upstream commits that are not in this repo yet. Changes nothing.
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../lib/init.sh"

if ! command -v git &>/dev/null || ! command -v jq &>/dev/null; then
    _log ERROR "git and jq are required."
    exit 1
fi

START="$EPOCHREALTIME"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

# Marks each file a secondary entry changed: NEW if this repo lacks it, SKIP if the primary has it.
list_new_files() {
    local dir="$1" pinned="$2" head="$3" from="$4" to="$5"
    local file target
    while IFS= read -r file; do
        target="$to${file#"$from"}"
        if [ -e "$REPO_DIR/$target" ]; then
            echo "  SKIP (primary owns) $target"
        else
            echo "  NEW $target"
        fi
    done < <(git -C "$dir" diff --no-renames --name-only --diff-filter=AM "$pinned" "$head" -- "$from")
}

# Prints one map entry: its new commits, then its new files if the entry is secondary.
list_map() {
    local name="$1" dir="$2" pinned="$3" head="$4" index="$5" map_index="$6"
    local from to role exclude log total
    IFS='|' read -r from to role < <(jq -r ".sources[$index].map[$map_index] | \"\(.from)|\(.to)|\(.role)\"" "$UPSTREAM_FILE")

    # An exclude that contains this entry's path does not apply to it; a more specific entry owns its own path.
    local pathspec=("${from:-.}")
    while IFS= read -r exclude; do
        [[ -n "$from" && "$from/" == "$exclude/"* ]] && continue
        pathspec+=(":(exclude)$exclude")
    done < <(jq -r --arg from "$from" ".sources[$index] | (.exclude[]?), (.map[].from | select(. != \$from and startswith(\$from + \"/\")))" "$UPSTREAM_FILE")

    log=$(git -C "$dir" log --no-merges --oneline "$pinned..$head" -- "${pathspec[@]}")
    total=$(grep -c . <<<"$log")
    echo "$name: ${from:-.} -> $to ($role)"
    if [ "$total" -eq 0 ]; then
        echo "  no new commits"
    else
        sed 's/^/  /' <<<"$log"
    fi
    if [ "$role" = "secondary" ]; then
        list_new_files "$dir" "$pinned" "$head" "$from" "$to"
    fi
}

# Prints the new upstream commits of one source, one block per map entry.
list_source() {
    local index="$1" name url branch pinned dir head map_count map_index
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
    if ! git -C "$dir" cat-file -e "$pinned^{commit}" 2>/dev/null; then
        echo "$name: behind (pinned commit ${pinned:0:7} not found upstream)"
        return
    fi

    map_count=$(jq ".sources[$index].map | length" "$UPSTREAM_FILE")
    for ((map_index = 0; map_index < map_count; map_index++)); do
        list_map "$name" "$dir" "$pinned" "$head" "$index" "$map_index"
    done
}

count=$(jq '.sources | length' "$UPSTREAM_FILE")
for ((i = 0; i < count; i++)); do
    list_source "$i"
done

ELAPSED=$(awk -v s="$START" -v e="$EPOCHREALTIME" 'BEGIN { printf "%.1f", e - s }')
echo "wall time: ${ELAPSED}s"
