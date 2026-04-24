#!/usr/bin/env bash
# Double-click installer for Pure Status (Claude Code status line).
# Does three safe things:
#   1. Copies statusline.sh into ~/.claude/statuslines/pure-status/
#   2. Backs up your current ~/.claude/settings.json (timestamped)
#   3. Uses `jq` to merge the new statusLine entry — everything else is preserved
# If you already had a custom statusLine, it's saved so Uninstall can restore it.

set -u

RED=$'\033[31m'; GREEN=$'\033[32m'; YELLOW=$'\033[33m'; BLUE=$'\033[34m'; DIM=$'\033[2m'; BOLD=$'\033[1m'; RESET=$'\033[0m'

say()   { printf '%s\n' "$*"; }
ok()    { printf '%s✓%s %s\n' "$GREEN" "$RESET" "$*"; }
info()  { printf '%s›%s %s\n' "$BLUE"  "$RESET" "$*"; }
warn()  { printf '%s!%s %s\n' "$YELLOW" "$RESET" "$*"; }
fail()  { printf '%s✗%s %s\n' "$RED"   "$RESET" "$*" >&2; }

pause_exit() {
  say ""
  say "${DIM}Press any key to close this window…${RESET}"
  # shellcheck disable=SC2034
  read -n 1 -s _ 2>/dev/null || true
  exit "${1:-0}"
}

trap 'fail "Install failed on line $LINENO"; pause_exit 1' ERR
set -e

# Locate ourselves (works when double-clicked or run from terminal)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE="$SCRIPT_DIR/statusline.sh"

say ""
say "${BOLD}Pure Status — installer${RESET}"
say "${DIM}A Pure/p10k-style status line for Claude Code.${RESET}"
say ""

# --- Check that statusline.sh is next to us ---
if [ ! -f "$SOURCE" ]; then
  fail "Can't find 'statusline.sh' next to this installer."
  say "  Make sure you unzipped the whole folder and kept the files together."
  pause_exit 1
fi
ok "Found statusline.sh"

# --- Check jq ---
if ! command -v jq >/dev/null 2>&1; then
  warn "'jq' is not installed — needed to safely edit your settings."
  say ""
  if command -v brew >/dev/null 2>&1; then
    say "Homebrew is available. Install jq with:"
    say "  ${BOLD}brew install jq${RESET}"
  else
    say "Install Homebrew first, then jq:"
    say "  ${BOLD}/bin/bash -c \"\$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\"${RESET}"
    say "  ${BOLD}brew install jq${RESET}"
  fi
  say ""
  say "Re-run this installer once jq is installed."
  pause_exit 1
fi
ok "jq is installed"

# --- Config paths ---
CONFIG_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
SETTINGS="$CONFIG_DIR/settings.json"
INSTALL_DIR="$CONFIG_DIR/statuslines/pure-status"
TARGET="$INSTALL_DIR/statusline.sh"
REPLACED_FILE="$INSTALL_DIR/.replaced.json"

mkdir -p "$INSTALL_DIR"
ok "Install folder ready: ${DIM}$INSTALL_DIR${RESET}"

# --- Copy script into install folder ---
cp "$SOURCE" "$TARGET"
chmod +x "$TARGET"
ok "Copied statusline.sh"

# --- Ensure settings.json exists ---
if [ ! -f "$SETTINGS" ]; then
  echo '{}' > "$SETTINGS"
  info "Created fresh settings.json"
fi

# --- Validate existing settings.json ---
if ! jq empty "$SETTINGS" >/dev/null 2>&1; then
  fail "Your settings.json is not valid JSON. Refusing to touch it."
  say "  Path: $SETTINGS"
  pause_exit 1
fi
ok "Existing settings.json is valid"

# --- Backup ---
STAMP=$(date +%Y%m%d-%H%M%S)
BACKUP="$SETTINGS.bak.$STAMP"
cp "$SETTINGS" "$BACKUP"
ok "Backed up settings to ${DIM}$BACKUP${RESET}"

# --- Save previous statusLine (if any) so uninstall can restore it ---
PREV=$(jq -c '.statusLine // empty' "$SETTINGS")
if [ -n "$PREV" ]; then
  printf '%s\n' "$PREV" > "$REPLACED_FILE"
  info "Saved your previous statusLine (for safe restore on uninstall)"
else
  # no previous — make sure we don't carry a stale replaced-file across reinstalls
  rm -f "$REPLACED_FILE"
fi

# --- Merge in new statusLine (preserves every other key) ---
TMP=$(mktemp)
jq --arg cmd "bash \"$TARGET\"" \
   '.statusLine = {type: "command", command: $cmd}' \
   "$SETTINGS" > "$TMP"
mv "$TMP" "$SETTINGS"
ok "Updated settings.json"

say ""
say "${GREEN}${BOLD}All set.${RESET}"
say ""
say "Restart Claude Code (or start a new session) to see the new status line."
say ""
say "${DIM}To remove it later: double-click \"Uninstall Pure Status.command\".${RESET}"
pause_exit 0
