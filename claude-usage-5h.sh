#!/usr/bin/env bash
# Claude Code 5-hour limit status bar, e.g. "5h ▓░░░░ 🟢 2h05m".
# Shows account-wide usage of the 5-hour limit and the time until it resets.
# Uses the same cached API response as claude-usage-7d.sh.

set -euo pipefail

# shellcheck source=usage-cache.sh
source "$(dirname "${BASH_SOURCE[0]}")/usage-cache.sh"

response=$(get_usage)
PCT=$(echo "$response" | jq -er '.five_hour | objects | .utilization // 0 | floor')
resets_at=$(echo "$response" | jq -r '.five_hour.resets_at // empty')

# resets_at is empty when no 5-hour window is open.
countdown=""
if [ -n "$resets_at" ]; then
  left=$(( $(parse_iso_epoch "$resets_at") - $(date +%s) ))
  if [ "$left" -gt 0 ]; then
    countdown=$(printf " %dh%02dm" $(( left / 3600 )) $(( left % 3600 / 60 )))
  else
    PCT=0 # the window has reset since the response was cached
  fi
fi

# Build a 5-slot progress bar: each slot = 20%.
filled=$(( (PCT + 10) / 20 ))
[ "$filled" -gt 5 ] && filled=5
bar=""
for i in 1 2 3 4 5; do
  if [ "$i" -le "$filled" ]; then
    bar="${bar}▓"
  else
    bar="${bar}░"
  fi
done

# Icon: green <50%, yellow 50-90%, red 90%+
if [ "$PCT" -ge 90 ]; then
  icon="🔴"
elif [ "$PCT" -ge 50 ]; then
  icon="🟡"
else
  icon="🟢"
fi

printf "5h %s %s%s\n" "$bar" "$icon" "$countdown"
