# Scoreline landing page at wcsl.jeromtom.com

Date: 2026-07-02
Status: approved by Jerom, implemented alongside the rename from wc-statusline to Scoreline

## Purpose

A public landing page that explains Scoreline ("The scoreline in your statusline"), shows it working with real live data, and funnels visitors to the GitHub repo and the install command.

## Rename scope

Repo folder `wc-statusline/` becomes `scoreline/`, `worldcup.sh` becomes `scoreline.sh`, the installed command becomes `scoreline` (old `worldcup` symlink removed by install.sh), and Jerom's `~/.claude/statusline-command.sh` segment points at the new path. Environment variable names (`WC_*`) and the cache directory stay unchanged.

## Page

Static site, no framework, no build step: `site/index.html`, `site/style.css`, `site/app.js`.

Sections in order:

1. **Hero**: name, tagline, one-line pitch, and a mock macOS terminal window rendering a realistic Claude Code statusline whose final segment is the live World Cup score, fetched client-side from the ESPN scoreboard API (CORS verified open with `access-control-allow-origin: *`). Falls back to a frozen realistic example if the fetch fails or returns no events.
2. **Live scorebug strip**: today's matches as broadcast-style score bugs. Live matches pulse green with the match clock, finished matches are dimmed with FT/AET/pens, upcoming matches show kickoff time in the visitor's local timezone. Reuses the same single fetch as the hero.
3. **Install**: clone + install.sh snippet with a copy button.
4. **How it works**: three cards covering the cache-first hot path (about 34 ms), the lock-guarded background refresh (60 s live TTL, 5 min idle), and silent failure keeping the statusline clean.
5. **Modes and integration**: terminal-styled snippets for `scoreline`, `scoreline watch`, `scoreline statusline`, plus Claude Code settings JSON and the append-a-segment pattern for existing statusline scripts.
6. **Footer**: GitHub link, MIT license, unofficial ESPN data disclaimer, author credit.

Design language: terminal x broadcast. Dark stadium-night background with a subtle floodlight gradient, JetBrains Mono for terminal and score content, ANSI-green accent, scorebug strip styled after TV score graphics. No em dashes in copy.

## Data flow

`app.js` makes one GET to `https://site.api.espn.com/apis/site/v2/sports/soccer/fifa.world/scoreboard` on load, renders hero segment and scorebugs from it, and re-fetches every 60 seconds while the tab is visible. Any error leaves the static fallback content in place; no error states are shown to visitors.

## Hosting and deployment

- Public GitHub repo `jeromtom/scoreline` containing the tool and the site.
- GitHub Pages via the standard actions/deploy-pages workflow publishing `site/`.
- `site/CNAME` containing `wcsl.jeromtom.com`.
- DNS (Jerom's manual step): CNAME record `wcsl` pointing to `jeromtom.github.io`.

## Testing

Local: open the page from the filesystem or a local server, screenshot with Playwright, verify both the live-data state and the fallback state (by blocking the API origin). Post-deploy: verify the GitHub Pages URL serves the page and the custom domain once DNS propagates.
