#!/usr/bin/env bash
# Double-click uninstaller for Pure Status.
# Restores the previous statusLine if one was saved during install,
# otherwise removes the statusLine field entirely. Always backs up first.

set -u

RED=$'\033[31m'; GREEN=$'\033[32m'; YELLOW=$'\033[33m'; BLUE=$'\033[34m'; DIM=$'\033[2m'; BOLD=$'\033[1m'; RESET=$'\033[0m'

say()  { printf '%s\n' "$*"; }
ok()   { printf '%s✓%s %s\n' "$GREEN" "$RESET" "$*"; }
info() { printf '%s›%s %s\n' "$BLUE"  "$RESET" "$*"; }
warn() { printf '%s!%s %s\n' "$YELLOW" "$RESET" "$*"; }
fail() { printf '%s✗%s %s\n' "$RED"   "$RESET" "$*" >&2; }

pause_exit() {
  say ""
  say "${DIM}Press any key to close this window…${RESET}"
  read -n 1 -s _ 2>/dev/null || true
  exit "${1:-0}"
}

trap 'fail "Uninstall failed on line $LINENO"; pause_exit 1' ERR
set -e

say ""
say "${BOLD}Pure Status — uninstaller${RESET}"
say ""

if ! command -v jq >/dev/null 2>&1; then
  fail "'jq' is required to safely edit your settings."
  say "  Install with: ${BOLD}brew install jq${RESET}"
  pause_exit 1
fi

CONFIG_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
SETTINGS="$CONFIG_DIR/settings.json"
INSTALL_DIR="$CONFIG_DIR/statuslines/pure-status"
REPLACED_FILE="$INSTALL_DIR/.replaced.json"

if [ ! -f "$SETTINGS" ]; then
  warn "No settings.json found — nothing to clean up there."
else
  if ! jq empty "$SETTINGS" >/dev/null 2>&1; then
    fail "Your settings.json is not valid JSON. Refusing to touch it."
    pause_exit 1
  fi

  STAMP=$(date +%Y%m%d-%H%M%S)
  BACKUP="$SETTINGS.bak.$STAMP"
  cp "$SETTINGS" "$BACKUP"
  ok "Backed up settings to ${DIM}$BACKUP${RESET}"

  TMP=$(mktemp)
  if [ -f "$REPLACED_FILE" ]; then
    jq --slurpfile prev "$REPLACED_FILE" '.statusLine = $prev[0]' "$SETTINGS" > "$TMP"
    mv "$TMP" "$SETTINGS"
    ok "Restored your previous statusLine"
  else
    jq 'del(.statusLine)' "$SETTINGS" > "$TMP"
    mv "$TMP" "$SETTINGS"
    ok "Removed statusLine from settings"
  fi
fi

# Remove install folder
if [ -d "$INSTALL_DIR" ]; then
  rm -rf "$INSTALL_DIR"
  ok "Removed ${DIM}$INSTALL_DIR${RESET}"
fi

say ""
say "${GREEN}${BOLD}Uninstalled.${RESET}"
say ""
say "Restart Claude Code (or start a new session) for the change to take effect."
say "${DIM}Backup files (settings.json.bak.*) are still in $CONFIG_DIR if you ever need them.${RESET}"
pause_exit 0
