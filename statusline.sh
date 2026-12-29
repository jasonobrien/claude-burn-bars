#!/usr/bin/env bash
# Example Claude Code status line script.
# Combines the 5h limit bar and 7d burn-rate bar into a single line.
#
# Reads the Claude Code status line JSON from STDIN. The bars come from
# claude-usage-5h.sh and claude-usage-7d.sh, which share a cached response.
#
# Output:  🧠 Opus │ 📁 my_project │ 5h ▓░░░░ 🟢 2h05m │ 3/7d ▓▓░░░ 🟢
#
# Installation:
#   1. Copy to ~/.claude/statusline.sh (or anywhere you like)
#   2. chmod +x ~/.claude/statusline.sh
#   3. Edit the WEEKEND_DAYS variable below to match your locale
#   4. Add to ~/.claude/settings.json:
#      { "statusLine": { "type": "command", "command": "~/.claude/statusline.sh" } }

set -euo pipefail

# --- Configuration ---
# Set weekend days for the 7d burn-rate calculation.
# 1=Mon … 7=Sun.  Examples: "5,6" (Israel), "6,7" (most countries), "" (none).
WEEKEND_DAYS="5,6"

input=$(cat)

# --- Model name and project folder ---
MODEL=$(echo "$input" | jq -r '.model.display_name')
DIR=$(echo "$input" | jq -r '.workspace.project_dir' | xargs basename)

# --- 5h limit bar ---
bar_5h=$(claude-usage-5h.sh 2>/dev/null || echo "5h ????? ⚪")

# --- 7d burn-rate bar (from cached CLI script) ---
bar_7d=$(claude-usage-7d.sh -b -w "$WEEKEND_DAYS" 2>/dev/null || echo "7d ????? ⚪")

printf "🧠 %s │ 📁 %s │ %s │ %s\n" "$MODEL" "$DIR" "$bar_5h" "$bar_7d"
