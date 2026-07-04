# Changelog

## v1.0.0 — 2026-07-04

First public release.

- Pure / p10k aesthetic: dotted 10-dot meters, aligned label column, green→red usage gradient
- Rows: path, repo (`name · ⎇ branch · +N/-N`), model (`· effort · ⚡ fast`), tokens (`in/out · $cost · duration`), context, 5-hour + weekly rate limits, per-model weekly caps (e.g. `fable`), extra-usage meter with prepaid credit wallet, account (`org · plan tier · credit grants`), full session UUID
- Per-model weekly caps and credit wallet fetched from the same API endpoints Claude Code's `/usage` uses; cached 10 min, fetched in a detached background job (rendering never blocks on network)
- Placeholder bars (`…`) for rows whose data hasn't arrived — new sessions render a complete, stable layout
- Stale-data guards: rate-limit rows suppressed until the session completes a real API call, and windows whose reset time has passed are dropped (fixes the phantom `current 100%` on new sessions)
- Full `CLAUDE_CONFIG_DIR` multi-profile support: per-profile account, credentials, and cache
- macOS (keychain) + Linux (`.credentials.json`) credential support
- Installer/uninstaller with timestamped settings backups and exact restore of any previous statusline
