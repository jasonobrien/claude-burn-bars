# shellcheck shell=bash
# Shared helpers, sourced by claude-usage-5h.sh and claude-usage-7d.sh.
#
# Both limits come from one API response, kept in one cache file, so every
# Claude Code session shows the same numbers.

CACHE_TTL=300
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/claude-usage"
RETRY_AFTER=60 # seconds to wait after a fetch attempt before trying another

fetch_from_api() {
  local token
  if [[ "$(uname)" == "Darwin" ]]; then
    token=$(
      security find-generic-password -s "Claude Code-credentials" -w 2>/dev/null \
        | jq -r '.claudeAiOauth.accessToken'
    )
  else
    token=$(
      jq -r '.claudeAiOauth.accessToken' "$HOME/.claude/.credentials.json" 2>/dev/null
    )
  fi

  if [ -z "$token" ] || [ "$token" = "null" ]; then
    echo "Error: could not retrieve Claude Code access token" >&2
    return 1
  fi

  curl -s -f --max-time 5 \
    -H "Accept: application/json" \
    -H "Content-Type: application/json" \
    -H "User-Agent: claude-code/2.0.32" \
    -H "Authorization: Bearer $token" \
    -H "anthropic-beta: oauth-2025-04-20" \
    "https://api.anthropic.com/api/oauth/usage" \
  || { echo "Error: API request failed" >&2; return 1; }
}

# Succeed if file $1 is missing or older than $2 seconds.
older_than() {
  [ ! -f "$1" ] && return 0
  local mtime
  if [[ "$(uname)" == "Darwin" ]]; then
    mtime=$(stat -f %m "$1" 2>/dev/null || echo 0)
  else
    mtime=$(stat -c %Y "$1" 2>/dev/null || echo 0)
  fi
  [ $(( $(date +%s) - mtime )) -gt "$2" ]
}

# Print the usage response, refreshing the cache when it is older than
# CACHE_TTL. An empty CACHE_TTL always fetches live.
get_usage() {
  if [ -z "$CACHE_TTL" ]; then
    fetch_from_api
    return
  fi

  local cache="$CACHE_DIR/7d-response.json" attempt="$CACHE_DIR/last-attempt" tmp
  # The attempt marker stops many sessions fetching at once, and stops every
  # redraw retrying while the API is failing.
  if older_than "$cache" "$CACHE_TTL" && older_than "$attempt" "$RETRY_AFTER"; then
    mkdir -p "$CACHE_DIR"
    touch "$attempt"
    tmp=$(mktemp "$CACHE_DIR/response.XXXXXX")
    # Rename into place so other sessions never read a partial file. If the
    # fetch fails, keep the old response.
    if fetch_from_api > "$tmp" && jq -e '.seven_day' "$tmp" >/dev/null 2>&1; then
      mv "$tmp" "$cache"
    else
      rm -f "$tmp"
    fi
  fi
  cat "$cache"
}

# Convert an ISO 8601 timestamp (optional fractional seconds, tz offset) to
# Unix epoch.
parse_iso_epoch() {
  local ts="$1"
  if [[ "$(uname)" == "Darwin" ]]; then
    # Strip fractional seconds; convert +HH:MM to +HHMM for BSD date.
    ts=$(printf '%s' "$ts" \
      | sed 's/\.[0-9]*//' \
      | sed 's/\([+-][0-9][0-9]\):\([0-9][0-9]\)$/\1\2/')
    date -j -f "%Y-%m-%dT%H:%M:%S%z" "$ts" "+%s"
  else
    date -d "$ts" "+%s"
  fi
}
