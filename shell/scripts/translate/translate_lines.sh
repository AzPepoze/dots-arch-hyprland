#!/usr/bin/env bash
# Usage: echo '["a","b"]' | translate_lines.sh <target_lang>
# Prints a JSON array of translations in the same order. Empty input stays empty.
set -euo pipefail

# ============================
# Config
# ============================
ENDPOINT="https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&dt=t"
TIMEOUT_SECONDS=15

# ============================
# Helpers
# ============================
# One request for all lines; one line per item, so inner newlines become spaces.
translate_batch() {
    local target=$1 text=$2
    curl -4 -sS -m "$TIMEOUT_SECONDS" "${ENDPOINT}&tl=${target}" --data-urlencode "q=${text}" \
        | jq -r '[.[0][][0]] | join("")'
}

translate_each() {
    local target=$1 line
    while IFS= read -r line; do
        if [[ -n $line ]]; then
            trans -4 -brief -no-autocorrect ":$target" <<<"$line" | tr '\n' ' '
        fi
        echo
    done
}

# ============================
# Entry point
# ============================
target=$1
input=$(jq -r '.[] | tostring | gsub("\n"; " ")')
expected=$(jq -n --arg s "$input" '$s | split("\n") | length')

output=$(translate_batch "$target" "$input" || true)
got=$(jq -n --arg s "$output" '$s | split("\n") | length')
if [[ -z $output || $got != "$expected" ]]; then
    output=$(translate_each "$target" <<<"$input")
fi

jq -R -s -c --argjson n "$expected" 'split("\n")[:$n]' <<<"$output"
