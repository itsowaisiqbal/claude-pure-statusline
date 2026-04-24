# Pure Status

A clean, multi-line status line for [Claude Code](https://claude.com/claude-code) — Pure / Powerlevel10k aesthetic.

```
~/Workspace/MyProject
main  ⌥feat-x
Claude Opus 4.7  ·  explanatory
Session (Apr 25 9:00pm) [███░░░ 45%]  │  Week (May 1 9:00pm) [█░░░░░ 18%]
Ctx [██░░░░ 34%]
```

Each line only appears when it has data — fresh sessions show just the path and model.

## Install (macOS)

1. Download this folder (Code → Download ZIP) and unzip it.
2. Double-click **`Install Pure Status.command`**.
3. The first time, macOS will block it. Right-click the file → **Open** → **Open** in the warning dialog. (You only do this once.)
4. Restart Claude Code.

That's it.

## Uninstall

Double-click **`Uninstall Pure Status.command`**. It puts your previous status line back exactly as it was (or removes it if you didn't have one), and leaves a timestamped backup of your settings just in case.

## Requirements

- macOS
- [`jq`](https://stedolan.github.io/jq/) — the installer will tell you how to install it if it's missing (`brew install jq`).
- Claude Code (any recent version that supports the `statusLine` setting).

## What the installer touches

- Copies `statusline.sh` into `~/.claude/statuslines/pure-status/`.
- Adds (only) the `statusLine` field to `~/.claude/settings.json` using `jq` — every other key is preserved byte-for-byte.
- Saves a timestamped backup of your `settings.json` before each change.
- If you already had a custom `statusLine`, saves it to `~/.claude/statuslines/pure-status/.replaced.json` so the uninstaller can restore it.

The installer is idempotent — running it twice is safe.

## What you'll see

- **Path** — current working directory, with `~` for your home.
- **Branch** — current git branch, plus `⌥worktree` if you're in one.
- **Model** — e.g. `Claude Opus 4.7`, with `· effort` suffix when an output style is active.
- **Session / Week** — Claude Code rate-limit usage with reset dates (`Apr 25 9:00pm`). Bars colour from green → yellow → orange → red as you approach the limit.
- **Ctx** — context-window usage for the current conversation.

## License

MIT — see `LICENSE`.
