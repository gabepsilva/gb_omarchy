#!/usr/bin/env bash
# gb_omarchy - restore Omarchy's stock Caps Lock / Compose behaviour.
set -euo pipefail

XKB_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/xkb"
INPUT_LUA="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/input.lua"
BEGIN="-- >>> gb_omarchy: caps-compose-swap >>>"
END="-- <<< gb_omarchy: caps-compose-swap <<<"

info() { printf '\033[1;34m::\033[0m %s\n' "$*"; }

if [[ -f "$INPUT_LUA" ]] && grep -qF -- "$BEGIN" "$INPUT_LUA"; then
  cp -a "$INPUT_LUA" "$INPUT_LUA.bak.$(date +%s)"
  sed -i "/$(printf '%s' "$BEGIN" | sed 's/[][\.*^$/]/\\&/g')/,/$(printf '%s' "$END" | sed 's/[][\.*^$/]/\\&/g')/d" "$INPUT_LUA"
  info "Removed override block from $INPUT_LUA"
else
  info "No override block found in $INPUT_LUA"
fi

for f in rules/evdev symbols/custom; do
  if [[ -f "$XKB_DIR/$f" ]] && grep -q 'gb_omarchy' "$XKB_DIR/$f"; then
    rm -f "$XKB_DIR/$f"
    info "Removed $XKB_DIR/$f"
  fi
done
rmdir "$XKB_DIR/rules" "$XKB_DIR/symbols" "$XKB_DIR" 2>/dev/null || true

if command -v hyprctl >/dev/null && hyprctl version >/dev/null 2>&1; then
  hyprctl reload >/dev/null
  info "Reloaded. kb_options: $(hyprctl getoption input:kb_options -j | sed -n 's/.*"str": *"\([^"]*\)".*/\1/p')"
fi
info "Back to stock: Caps Lock = Compose, both Shifts = Caps Lock."
