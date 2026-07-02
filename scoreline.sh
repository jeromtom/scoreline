#!/bin/sh
# scoreline.sh - Scoreline: the scoreline in your statusline.
# Live FIFA World Cup scores for your terminal and coding-agent status line.
#
# Data source: ESPN public scoreboard API (unofficial, no API key needed).
#
# Usage:
#   scoreline.sh              table of today's matches
#   scoreline.sh statusline   one compact cached segment for a statusline (never blocks)
#   scoreline.sh refresh      force-refresh the cache
#   scoreline.sh watch        auto-refreshing table, Ctrl-C to exit
#
# Environment:
#   WC_CACHE_DIR        cache location (default: ~/.cache/wc-statusline)
#   WC_LEAGUE           ESPN league slug (default: fifa.world)
#   WC_WATCH_INTERVAL   seconds between watch refreshes (default: 60)
#   NO_COLOR            disable ANSI colors

LEAGUE="${WC_LEAGUE:-fifa.world}"
URL="https://site.api.espn.com/apis/site/v2/sports/soccer/${LEAGUE}/scoreboard"
CACHE_DIR="${WC_CACHE_DIR:-$HOME/.cache/wc-statusline}"
CACHE="$CACHE_DIR/scoreboard-${LEAGUE}.json"
LOCK="$CACHE_DIR/refresh-${LEAGUE}.lock"
LIVE_TTL=60    # cache lifetime (s) while a match is live
IDLE_TTL=300   # cache lifetime (s) otherwise

MODE="${1:-table}"
TAB=$(printf '\t')

# ESPN dates look like "2026-07-02T00:00Z" (no seconds); normalize before fromdate
JQ_EPOCH='def todate_epoch: if test("T[0-9]{2}:[0-9]{2}Z$") then sub("Z$"; ":00Z") else . end | fromdate;'

# Colors (only when attached to a terminal or building a statusline segment)
if [ -n "$NO_COLOR" ]; then
  GRN="" DIM="" YEL="" RST=""
else
  GRN="$(printf '\033[32m')" DIM="$(printf '\033[2m')" YEL="$(printf '\033[33m')" RST="$(printf '\033[0m')"
fi

have_jq() { command -v jq >/dev/null 2>&1; }

# Seconds since the cache file was written (BSD and GNU stat)
cache_age() {
  [ -f "$CACHE" ] || { echo 999999; return; }
  mtime=$(stat -f %m "$CACHE" 2>/dev/null || stat -c %Y "$CACHE" 2>/dev/null) || { echo 999999; return; }
  echo $(( $(date +%s) - mtime ))
}

cache_ttl() {
  if [ -f "$CACHE" ] && jq -e '[.events[]? | select(.status.type.state == "in")] | length > 0' "$CACHE" >/dev/null 2>&1; then
    echo "$LIVE_TTL"
  else
    echo "$IDLE_TTL"
  fi
}

# Fetch the scoreboard and replace the cache atomically. Silent on failure,
# keeping the last good cache in place.
do_refresh() {
  mkdir -p "$CACHE_DIR" || return 1
  tmp="$CACHE.tmp.$$"
  if curl -s --compressed --max-time 8 "$URL" -o "$tmp" \
     && jq -e '.events' "$tmp" >/dev/null 2>&1; then
    mv "$tmp" "$CACHE"
  else
    rm -f "$tmp"
    return 1
  fi
}

# Kick off a background refresh if nobody else is already doing one.
refresh_in_background() {
  mkdir -p "$CACHE_DIR" || return
  # Clear a lock left behind by a killed refresh (older than 60 s)
  if [ -d "$LOCK" ]; then
    lock_mtime=$(stat -f %m "$LOCK" 2>/dev/null || stat -c %Y "$LOCK" 2>/dev/null)
    [ -n "$lock_mtime" ] && [ $(( $(date +%s) - lock_mtime )) -gt 60 ] && rmdir "$LOCK" 2>/dev/null
  fi
  if mkdir "$LOCK" 2>/dev/null; then
    ( "$0" refresh >/dev/null 2>&1; rmdir "$LOCK" 2>/dev/null ) >/dev/null 2>&1 &
  fi
}

# One compact line: live matches first, else next kickoff, else last result.
# Reads only the cache, so it returns in milliseconds.
print_statusline() {
  have_jq || exit 0
  if [ "$(cache_age)" -gt "$(cache_ttl)" ]; then
    refresh_in_background
  fi
  [ -f "$CACHE" ] || exit 0

  live=$(jq -r '
    def score_line:
      .competitions[0].competitors as $c
      | ($c[] | select(.homeAway == "home")) as $h
      | ($c[] | select(.homeAway == "away")) as $a
      | (if $h.shootoutScore then " (\($h.shootoutScore)-\($a.shootoutScore)p)" else "" end) as $pens
      | "\($h.team.abbreviation) \($h.score)-\($a.score)\($pens) \($a.team.abbreviation)";
    [.events[]? | select(.status.type.state == "in")
     | score_line + " \(.status.displayClock)"]
    | .[0:2] | join(" | ")' "$CACHE" 2>/dev/null)
  if [ -n "$live" ]; then
    printf '%s' "${GRN}⚽ ${live}${RST}"
    exit 0
  fi

  next=$(jq -r "$JQ_EPOCH"'
    [.events[]? | select(.status.type.state == "pre")]
    | sort_by(.date) | .[0] // empty
    | .competitions[0].competitors as $c
    | ($c[] | select(.homeAway == "home")) as $h
    | ($c[] | select(.homeAway == "away")) as $a
    | "\($h.team.abbreviation) v \($a.team.abbreviation)\t\(.date | todate_epoch)"' \
    "$CACHE" 2>/dev/null)
  if [ -n "$next" ]; then
    teams=${next%"$TAB"*}
    epoch=${next#*"$TAB"}
    kick=$(fmt_local_time "$epoch")
    printf '%s' "${DIM}⚽ ${teams} ${kick}${RST}"
    exit 0
  fi

  last=$(jq -r '
    [.events[]? | select(.status.type.state == "post")]
    | sort_by(.date) | last // empty
    | .competitions[0].competitors as $c
    | ($c[] | select(.homeAway == "home")) as $h
    | ($c[] | select(.homeAway == "away")) as $a
    | (if $h.shootoutScore then " (\($h.shootoutScore)-\($a.shootoutScore)p)" else "" end) as $pens
    | "\($h.team.abbreviation) \($h.score)-\($a.score)\($pens) \($a.team.abbreviation) \(.status.type.shortDetail)"' \
    "$CACHE" 2>/dev/null)
  [ -n "$last" ] && printf '%s' "${DIM}⚽ ${last}${RST}"
  exit 0
}

# Local kickoff time from an epoch: HH:MM if today, otherwise "Sat 23:30".
# Handles BSD (macOS) and GNU date.
fmt_local_time() {
  ep="$1"
  if date -r "$ep" +%H:%M >/dev/null 2>&1; then
    day=$(date -r "$ep" +%Y%m%d)
    [ "$day" = "$(date +%Y%m%d)" ] && date -r "$ep" +%H:%M || date -r "$ep" '+%a %H:%M'
  else
    day=$(date -d "@$ep" +%Y%m%d)
    [ "$day" = "$(date +%Y%m%d)" ] && date -d "@$ep" +%H:%M || date -d "@$ep" '+%a %H:%M'
  fi
}

print_table() {
  if ! have_jq; then
    echo "scoreline.sh: jq is required (brew install jq)" >&2
    exit 1
  fi
  # Foreground refresh when stale; fall back to the old cache if it fails
  if [ "$(cache_age)" -gt "$(cache_ttl)" ]; then
    do_refresh || true
  fi
  if [ ! -f "$CACHE" ]; then
    echo "scoreline.sh: could not reach ESPN and no cached data yet" >&2
    exit 1
  fi

  league_name=$(jq -r '.leagues[0].name // "FIFA World Cup"' "$CACHE")
  season=$(jq -r '.leagues[0].season.year // empty' "$CACHE")
  printf '%s%s %s%s  %s(%s)%s\n' "$YEL" "$league_name" "$season" "$RST" "$DIM" "$(date '+%a %d %b, %H:%M %Z')" "$RST"

  count=$(jq -r '.events | length' "$CACHE")
  if [ "$count" -eq 0 ]; then
    echo "No matches in today's window."
    exit 0
  fi

  jq -r "$JQ_EPOCH"'
    def line:
      .competitions[0].competitors as $c
      | ($c[] | select(.homeAway == "home")) as $h
      | ($c[] | select(.homeAway == "away")) as $a
      | (if $h.shootoutScore then " (\($h.shootoutScore)-\($a.shootoutScore)p)" else "" end) as $pens
      | (.competitions[0].venue.fullName // "") as $venue
      | (.date | todate_epoch) as $ep
      | if .status.type.state == "in" then
          "in\t\(.status.displayClock)\t\($h.team.abbreviation) \($h.score)-\($a.score)\($pens) \($a.team.abbreviation)\t\($venue)"
        elif .status.type.state == "post" then
          "post\t\(.status.type.shortDetail)\t\($h.team.abbreviation) \($h.score)-\($a.score)\($pens) \($a.team.abbreviation)\t\($venue)"
        else
          "pre\t\($ep)\t\($h.team.abbreviation) v \($a.team.abbreviation)\t\($venue)"
        end;
    .events | sort_by(.date) | .[] | line' "$CACHE" |
  while IFS="$TAB" read -r state when match venue; do
    if [ "$state" = "pre" ]; then
      when=$(fmt_local_time "$when")
    fi
    case "$state" in
      in)   printf '  %sLIVE %-8s%s %-28s %s%s%s\n' "$GRN" "$when" "$RST" "$match" "$DIM" "$venue" "$RST" ;;
      post) printf '  %s%-13s %-28s %s%s\n' "$DIM" "$when" "$match" "$venue" "$RST" ;;
      *)    printf '  %-13s %-28s %s%s%s\n' "$when" "$match" "$DIM" "$venue" "$RST" ;;
    esac
  done
}

case "$MODE" in
  statusline) print_statusline ;;
  refresh)    do_refresh ;;
  watch)
    interval="${WC_WATCH_INTERVAL:-60}"
    while :; do
      clear
      print_table
      printf '\n%sRefreshing every %ss, Ctrl-C to exit%s\n' "$DIM" "$interval" "$RST"
      sleep "$interval"
    done
    ;;
  table)      print_table ;;
  *)
    echo "usage: scoreline.sh [statusline|refresh|watch]" >&2
    exit 2
    ;;
esac
