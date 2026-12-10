#!/usr/bin/env bash
# Usage: API_KEY=<key> list-models.sh <base_url>   (API_KEY optional)
# Prints the model ids from <base_url>/models as a sorted JSON array.

base="${1:-}"
api_key="${API_KEY:-}"
base="${base%/}"

if [ -z "$base" ]; then
    echo "usage: API_KEY=<key> list-models.sh <base_url>" >&2
    exit 2
fi

# The key goes in through stdin so it never shows in the process list.
auth_args=()
if [ -n "$api_key" ]; then
    auth_args=(-H @-)
fi

body=$(printf 'Authorization: Bearer %s\n' "$api_key" | curl -sS -f --connect-timeout 3 -m 10 "${auth_args[@]}" "${base}/models")
curl_status=$?
if [ "$curl_status" -ne 0 ]; then
    echo "list-models: request to ${base}/models failed (curl exit ${curl_status})" >&2
    exit 1
fi

ids=$(printf '%s' "$body" | jq -c '[.data[].id] | sort' 2>/dev/null)
if [ -z "$ids" ]; then
    echo "list-models: ${base}/models did not return an OpenAI model list" >&2
    exit 1
fi
echo "$ids"
