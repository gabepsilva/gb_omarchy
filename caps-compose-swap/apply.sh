#!/usr/bin/env bash
# gb_omarchy - swap Caps Lock and Compose
#
#   Caps Lock key  -> real Caps Lock (LED works)
#   Both Shifts    -> Compose (Multi_key)
#
# Reverses Omarchy's default "compose:caps,shift:both_capslock_cancel".
# Run "make revert" to undo.

set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
XKB_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/xkb"
INPUT_LUA="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/input.lua"
OPTION="custom:compose_both_shifts"
BEGIN="-- >>> gb_omarchy: caps-compose-swap >>>"
END="-- <<< gb_omarchy: caps-compose-swap <<<"

info() { printf '\033[1;34m::\033[0m %s\n' "$*"; }
fail() { printf '\033[1;31m!!\033[0m %s\n' "$*" >&2; exit 1; }

# 1. Install the custom XKB rules + symbols ---------------------------------
info "Installing XKB files into $XKB_DIR"
mkdir -p "$XKB_DIR/rules" "$XKB_DIR/symbols"

for f in rules/evdev symbols/custom; do
  if [[ -e "$XKB_DIR/$f" ]] && ! grep -q 'gb_omarchy' "$XKB_DIR/$f"; then
    cp -a "$XKB_DIR/$f" "$XKB_DIR/$f.bak.$(date +%s)"
    info "  backed up existing $f"
  fi
  install -Dm644 "$REPO/xkb/$f" "$XKB_DIR/$f"
done

# 2. Validate BEFORE touching Hyprland --------------------------------------
info "Validating keymap with xkbcli"
if ! command -v xkbcli >/dev/null; then
  fail "xkbcli not found (install libxkbcommon-tools / xkbcommon)"
fi
layout="$(hyprctl getoption input:kb_layout -j 2>/dev/null | sed -n 's/.*"str": *"\([^"]*\)".*/\1/p')"
layout="${layout:-us}"
if ! xkbcli compile-keymap --layout "$layout" --options "$OPTION" >/dev/null 2>/tmp/gb_xkb_err; then
  sed 's/^/    /' /tmp/gb_xkb_err >&2
  fail "keymap failed to compile - nothing applied to Hyprland"
fi
info "  keymap compiles cleanly (layout: $layout)"

# 3. Patch Hyprland input.lua ------------------------------------------------
[[ -f "$INPUT_LUA" ]] || fail "not found: $INPUT_LUA"

if ! grep -qF -- "$BEGIN" "$INPUT_LUA"; then
  cp -a "$INPUT_LUA" "$INPUT_LUA.bak.$(date +%s)"
  info "Backed up $INPUT_LUA"
  cat >> "$INPUT_LUA" <<EOF

$BEGIN
-- Caps Lock behaves as Caps Lock; Compose moves to both Shifts together.
-- Replaces Omarchy's default "compose:caps,shift:both_capslock_cancel".
hl.config({
  input = {
    kb_options = "$OPTION",
  },
})
$END
EOF
  info "Appended override block to $INPUT_LUA"
else
  info "Override block already present - skipping"
fi

# 4. Reload and verify -------------------------------------------------------
if command -v hyprctl >/dev/null && hyprctl version >/dev/null 2>&1; then
  info "Reloading Hyprland"
  hyprctl reload >/dev/null
  errors="$(hyprctl configerrors 2>/dev/null || true)"
  if [[ -n "$errors" && "$errors" != "no errors" ]]; then
    printf '%s\n' "$errors" >&2
    fail "Hyprland reported config errors"
  fi
  info "  hyprctl configerrors: clean"
  info "  kb_options is now: $(hyprctl getoption input:kb_options -j | sed -n 's/.*"str": *"\([^"]*\)".*/\1/p')"
else
  info "Hyprland not running - changes apply at next login"
fi

cat <<'DONE'

Done.

  Caps Lock              -> Caps Lock (the LED should light up)
  Left Shift + Right Shift -> Compose

Your ~/.XCompose still works, just triggered by both Shifts now:
  BothShifts space n   -> your name
  BothShifts space e   -> your email
  BothShifts ' e       -> e-acute
  BothShifts ~ a       -> a-tilde
  BothShifts m h       -> heart emoji

Undo with "make revert"
DONE
