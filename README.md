# Scoreline

**The scoreline in your statusline.**

Live FIFA World Cup scores in your terminal and in your coding agent's status line (Claude Code, or any statusline framework that runs a shell command).

Built for people coding in between matches: a compact score segment sits in your status line and updates itself, so you never have to alt-tab to check whether it is still 1-0.

```
⚽ USA 1-0 BIH 45'+5'     while a match is live
⚽ AUS v EGY Fri 23:30    next kickoff (your local time) when nothing is live
⚽ BEL 3-2 SEN AET        last result when the day's matches are done
```

Website: [wcsl.jeromtom.com](https://wcsl.jeromtom.com)

## Requirements

- `curl` and `jq` (`brew install jq` on macOS)
- POSIX shell (works with `sh`, `bash`, `zsh`, on macOS and Linux)

No API key. Data comes from ESPN's public scoreboard API (unofficial, so it may change without notice).

## Install

```sh
git clone https://github.com/jeromtom/scoreline.git
cd scoreline
./install.sh          # symlinks scoreline.sh to ~/.local/bin/scoreline
```

Or just copy `scoreline.sh` anywhere and run it.

## Usage

```sh
scoreline              # table of today's matches
scoreline watch        # auto-refreshing table, Ctrl-C to exit
scoreline statusline   # one compact cached segment (for status lines)
scoreline refresh      # force-refresh the cache
```

## Claude Code status line

If you do not have a status line yet:

```json
// ~/.claude/settings.json
{
  "statusLine": { "type": "command", "command": "~/.local/bin/scoreline statusline" }
}
```

If you already have a statusline script, add a segment to it:

```sh
sl_str=$("$HOME/.local/bin/scoreline" statusline 2>/dev/null)
```

and append `$sl_str` to your line. The segment prints nothing when there is no match data, so your status line stays clean outside tournament windows.

## Codex CLI and other terminals

Codex CLI has no custom statusline hook, so use the command directly: run `scoreline` in any terminal pane, or type `! scoreline` inside a session that supports shell passthrough. `scoreline watch` gives you a small live dashboard in a spare pane.

## How it stays fast and polite

Status lines re-render constantly (Claude Code can call the command several times a second). Scoreline never fetches on that hot path:

- `scoreline statusline` only reads a local cache file and returns in a few milliseconds.
- If the cache is stale (60 s during a live match, 5 min otherwise), it kicks off one background refresh, guarded by a lock so concurrent renders never stampede ESPN.
- Network failures are silent: you keep seeing the last known score instead of a broken status line.

## Configuration

| Variable | Default | Meaning |
|---|---|---|
| `WC_CACHE_DIR` | `~/.cache/wc-statusline` | cache location |
| `WC_LEAGUE` | `fifa.world` | ESPN league slug (`fifa.wwc` for the Women's World Cup, `eng.1` for the Premier League, etc.) |
| `WC_WATCH_INTERVAL` | `60` | seconds between `watch` refreshes |
| `NO_COLOR` | unset | disable ANSI colors |

## License

MIT
