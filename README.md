# Pure Statusline

A clean, multi-line status line for [Claude Code](https://claude.com/claude-code) — Pure / Powerlevel10k aesthetic, dotted progress bars, and account/usage data no other statusline shows.

```
~/Workspace/MyProject
repo: my-project  ·  ⎇ main  ·  +66/-50
model    Fable 5  ·  ● xhigh  ·  ⚡ fast
tokens   in 116k  ·  out 2.1k  ·  $7.93  ·  1h 24m
context  ●●●○○○○○○○  34%  68k/200k
current  ●●●●●●○○○○  58%  ↻ 11:59am
weekly   ●●●○○○○○○○  32%  ↻ Jul 10 12:00pm
fable    ●○○○○○○○○○  4%   ↻ Jul 10 12:00pm
extra    ●○○○○○○○○○  11%  $5.61/$50.00  ·  $42.13 credits
account  My Organization  ·  Max 20x
session  186a7f8c-a047-4338-ad92-71c163ad7f2d
```

Rows that haven't loaded yet render as dim placeholder bars (`…`) instead of popping in later — a fresh session never looks broken.

## Why this one

Most statuslines show the data Claude Code hands them. This one also surfaces what Claude Code *doesn't* hand them:

- **Per-model weekly caps** (the `fable` row) — Max/Pro plans have separate weekly limits for top-tier models. This is the limit that locks you out of your best model, and it's only available via the API.
- **Extra-usage meter + credit wallet** (the `extra` row) — how much of your monthly extra-usage limit you've burned, and your actual prepaid credit balance (the "credits available" figure from claude.ai settings).
- **Account & plan** (the `account` row) — organization, plan tier (Max 20x / Pro / Team…), and any promotional credit grants. Invaluable if you run [multiple accounts via `CLAUDE_CONFIG_DIR`](#multiple-accounts--profiles): every terminal shows which account it's on.
- **Startup sanity** — Claude Code replays cached (sometimes stale or cross-profile) rate-limit data when a session starts, which naive statuslines render as a scary `current 100%`. This one gates those rows until the session has made a real API call and drops any window whose reset time already passed.

Plus the usual, done carefully: repo + branch + lines changed, model + effort level + fast-mode badge, live token in/out with session cost and duration, context-window meter, 5-hour and weekly rate-limit meters with reset times, and the full conversation UUID.

## Install

One-liner:

```bash
curl -fsSL https://raw.githubusercontent.com/itsowaisiqbal/claude-pure-statusline/main/install.sh | bash
```

Or the cautious way — clone, read the scripts, then:

```bash
git clone https://github.com/itsowaisiqbal/claude-pure-statusline.git
cd claude-pure-statusline
bash install.sh
```

Restart Claude Code (or start a new session) and you're done.

**macOS note:** the first time the account/usage rows refresh, macOS may show a keychain prompt (the script reads your Claude Code login token to call the usage API) — choose **Always Allow**.

## Requirements

- macOS or Linux
- [`jq`](https://jqlang.github.io/jq/) (`brew install jq` / `apt install jq`)
- `curl` (for the extra/per-model rows; everything else works offline)
- Claude Code 2.x with the `statusLine` setting

## How it gets its data (read this)

Transparency matters when a script touches your credentials, so here is everything it does:

1. **Statusline payload** — most rows come straight from the JSON Claude Code pipes to every statusline. Nothing leaves your machine.
2. **Your profile's config** (`~/.claude.json` or `$CLAUDE_CONFIG_DIR/.claude.json`) — read locally for the account row (organization, plan, credit grants). Nothing leaves your machine.
3. **The usage API** — for the `fable`/`extra` rows, the script reads your Claude Code OAuth token (macOS keychain, or `<config-dir>/.credentials.json` on Linux) and calls the same two `api.anthropic.com` endpoints Claude Code's own `/usage` screen uses. The token is sent **only** to `api.anthropic.com`, is never written to disk or logged, and responses are cached for 10 minutes at `<config-dir>/cache/statusline-usage.json`. The fetch runs in a detached background job so rendering never blocks on the network.

If any of that fails — no network, no token, no jq — the affected rows simply don't render. The script never breaks your session.

**Disclaimer:** the usage endpoints are the ones Claude Code itself calls, but they're not a documented public API. Anthropic may change them; if a row disappears after an update, check the issues here.

## Multiple accounts / profiles

If you run separate Claude Code accounts via `CLAUDE_CONFIG_DIR` (e.g. personal + work), install once per profile:

```bash
CLAUDE_CONFIG_DIR="$HOME/.claude-work" bash install.sh
```

Every row — account, plan, credits, rate limits — resolves per profile, so each terminal shows the truth about the account it's actually using.

## What the installer touches

- Copies `statusline.sh` into `<config-dir>/statuslines/pure-statusline/`.
- Adds (only) the `statusLine` key to `<config-dir>/settings.json` via `jq` — every other key is preserved.
- Saves a timestamped backup of `settings.json` before each change.
- If you already had a custom `statusLine`, it's saved so `uninstall.sh` can restore it exactly.
- Idempotent — running it twice is safe.

## Uninstall

```bash
bash uninstall.sh
```

Restores your previous statusline (or removes the key if you had none), deletes the installed files and cache, and leaves a timestamped settings backup just in case.

## License

MIT — see [LICENSE](LICENSE).
