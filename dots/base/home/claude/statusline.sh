#!/bin/bash
input=$(cat)

if command -v jq >/dev/null 2>&1; then
  fields=$(jq -r '[.model.display_name, .context_window.total_input_tokens, .context_window.context_window_size, .context_window.used_percentage, .rate_limits.five_hour.used_percentage, .rate_limits.seven_day.used_percentage] | map(. // "-") | @tsv' <<<"$input")
else
  fields=$(python3 -c '
import json, sys
d = json.load(sys.stdin)
def g(*keys):
    v = d
    for k in keys:
        v = v.get(k) if isinstance(v, dict) else None
    return "-" if v is None else v
paths = [("model", "display_name"), ("context_window", "total_input_tokens"), ("context_window", "context_window_size"), ("context_window", "used_percentage"), ("rate_limits", "five_hour", "used_percentage"), ("rate_limits", "seven_day", "used_percentage")]
print("\t".join(str(g(*p)) for p in paths))
' <<<"$input")
fi

IFS=$'\t' read -r model used size pct five week <<<"$fields"

C_MODEL=$'\e[1;36m'; C_DIM=$'\e[90m'; C_OFF=$'\e[0m'
level() { local n=${1%.*}; if [ "$n" -ge 80 ]; then printf '\e[31m'; elif [ "$n" -ge 50 ]; then printf '\e[33m'; else printf '\e[32m'; fi; }
sep="${C_DIM} · ${C_OFF}"

line=""
[ "$model" != "-" ] && line="${C_MODEL}${model}${C_OFF}"
if [ "$used" != "-" ] && [ "$size" != "-" ]; then
  ctx="$((used / 1000))k/$((size / 1000))k"
  [ "$pct" != "-" ] && ctx="$(level "$pct")${ctx} (${pct%.*}%)${C_OFF}"
  line="${line}${sep}${ctx}"
fi
[ "$five" != "-" ] && line="${line}${sep}5h $(level "$five")${five%.*}%${C_OFF}"
[ "$week" != "-" ] && line="${line}${sep}7d $(level "$week")${week%.*}%${C_OFF}"

printf '%s\n' "$line"
