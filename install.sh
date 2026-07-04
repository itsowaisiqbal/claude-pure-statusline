#!/usr/bin/env bash
# Installer for Pure Statusline (Claude Code status line).
# Run from a clone/unzip of the repo:
#   bash install.sh
# or straight from GitHub:
#   curl -fsSL https://raw.githubusercontent.com/itsowaisiqbal/claude-pure-statusline/main/install.sh | bash
#
# Does three safe things:
#   1. Copies statusline.sh into ~/.claude/statuslines/pure-statusline/
#      (or $CLAUDE_CONFIG_DIR/... if you use per-profile config dirs)
#   2. Backs up your current settings.json (timestamped)
#   3. Uses `jq` to merge the new statusLine entry — everything else is preserved
# If you already had a custom statusLine, it's saved so uninstall.sh can restore it.

set -u

RED=$'\033[31m'; GREEN=$'\033[32m'; YELLOW=$'\033[33m'; BLUE=$'\033[34m'; DIM=$'\033[2m'; BOLD=$'\033[1m'; RESET=$'\033[0m'

say()   { printf '%s\n' "$*"; }
ok()    { printf '%s✓%s %s\n' "$GREEN" "$RESET" "$*"; }
info()  { printf '%s›%s %s\n' "$BLUE"  "$RESET" "$*"; }
warn()  { printf '%s!%s %s\n' "$YELLOW" "$RESET" "$*"; }
fail()  { printf '%s✗%s %s\n' "$RED"   "$RESET" "$*" >&2; }

trap 'fail "Install failed on line $LINENO"; exit 1' ERR
set -e

REPO_RAW="https://raw.githubusercontent.com/itsowaisiqbal/claude-pure-statusline/main"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-.}")" 2>/dev/null && pwd)"
SOURCE="$SCRIPT_DIR/statusline.sh"

say ""
say "${BOLD}Pure Statusline — installer${RESET}"
say "${DIM}A Pure/p10k-style status line for Claude Code.${RESET}"
say ""

# --- Locate statusline.sh (next to us, or download when curl-piped) ---
if [ -f "$SOURCE" ]; then
  ok "Found statusline.sh"
else
  info "statusline.sh not found locally — downloading from GitHub…"
  SOURCE="$(mktemp)"
  if ! curl -fsSL "$REPO_RAW/statusline.sh" -o "$SOURCE"; then
    fail "Download failed. Clone the repo and run 'bash install.sh' from inside it."
    exit 1
  fi
  ok "Downloaded statusline.sh"
fi

# --- Check jq ---
if ! command -v jq >/dev/null 2>&1; then
  warn "'jq' is not installed — needed to safely edit your settings."
  say ""
  case "$(uname -s)" in
    Darwin) say "Install it with:  ${BOLD}brew install jq${RESET}" ;;
    *)      say "Install it with:  ${BOLD}sudo apt install jq${RESET}  (or dnf/pacman equivalent)" ;;
  esac
  say ""
  say "Re-run this installer once jq is installed."
  exit 1
fi
ok "jq is installed"

# --- Config paths ---
CONFIG_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
SETTINGS="$CONFIG_DIR/settings.json"
INSTALL_DIR="$CONFIG_DIR/statuslines/pure-statusline"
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
  exit 1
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
if [ "$(uname -s)" = "Darwin" ]; then
  say ""
  say "${DIM}Note: the first time the account/usage rows refresh, macOS may ask for${RESET}"
  say "${DIM}keychain access (reading your Claude Code login token) — choose Always Allow.${RESET}"
fi
say ""
say "${DIM}To remove it later, run: bash uninstall.sh${RESET}"
