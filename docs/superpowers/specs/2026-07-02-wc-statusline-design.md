# wc-statusline: live World Cup scores in the coding-agent status line

Date: 2026-07-02
Status: approved by Jerom, implemented

## Purpose

Show live FIFA World Cup 2026 scores while coding in Claude Code (status line segment) and Codex CLI (terminal command), without ever slowing down the status line render.

## Data source

ESPN public scoreboard API, no key required:
`https://site.api.espn.com/apis/site/v2/sports/soccer/fifa.world/scoreboard`

Verified live on 2026-07-02. Relevant fields: `events[].status.type.state` (`pre` / `in` / `post`), `status.displayClock`, `status.type.shortDetail` (FT, AET, Pens), `competitions[0].competitors[]` (`homeAway`, `team.abbreviation`, `score`, `shootoutScore`), `competitions[0].venue.fullName`, `date` (UTC, minute precision, no seconds). Responses are gzip-compressed, so curl needs `--compressed`. The API is unofficial; any schema change degrades the tool to an empty segment rather than a broken status line.

## Architecture

One POSIX shell script, `worldcup.sh` (curl + jq, matching the style of Jerom's existing `~/.claude/statusline-command.sh`), with four modes:

1. `statusline`: reads a local cache and prints one compact ANSI-colored segment in a few milliseconds. Priority: live matches (max 2, green, with match clock and shootout score if present), else next kickoff in local time (dim), else last result (dim), else nothing. Never fetches in the foreground; if the cache is stale it spawns a single lock-guarded background refresh and returns the cached value immediately.
2. `table` (default): today's matches with status, score or local kickoff time, and venue. Does a foreground refresh when stale, falling back to the old cache on network failure.
3. `watch`: clears and reprints the table every `WC_WATCH_INTERVAL` seconds (default 60).
4. `refresh`: fetches and atomically replaces the cache (write to temp file, validate with jq, then mv).

Cache TTL: 60 s while any match is `in`, 300 s otherwise. Cache lives in `~/.cache/wc-statusline/`, keyed by league slug (`WC_LEAGUE`, default `fifa.world`).

## Integration

- Claude Code: a small segment block appended to `~/.claude/statusline-command.sh`, following its existing `append` pattern. Empty output means the segment simply disappears.
- Codex CLI: no custom statusline hook exists, so the standalone `worldcup` command (symlinked to `~/.local/bin` by `install.sh`) is the interface there and in any terminal.
- Shareable as a standalone repo; the plain-text segment output makes it easy to adapt as a segment for statusline frameworks such as ccstatusline.

## Error handling

Missing jq, network failure, HTTP errors, or unexpected JSON all result in an empty statusline segment or a clear one-line stderr message in table mode. The last good cache is never clobbered by a failed fetch. A stale refresh lock (older than 60 s, for example from a killed process) is cleared automatically.

## Testing

Exercised against the live API during the Round of 32 (live match, finished matches, AET result) and against fixture caches for the pre-only, post-only, and empty-events states, plus a hot-path timing check (about 34 ms per statusline render) and a BSD/GNU compatibility pass for `stat` and `date`.
