#!/usr/bin/env bash
# gb_omarchy - make the power button actually open the Omarchy system menu
#
# One physical press emits KEY_POWER on BOTH ACPI power-button devices
# (PNP0C0C and LNXPWRBN). Hyprland registers both as keyboards, so the stock
# bind fires twice and "omarchy-menu toggle system" opens then instantly
# closes the menu. "summon" is idempotent, so a double fire is harmless.
#
# Run "make revert" to undo.

set -euo pipefail

BINDINGS="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/bindings.lua"
BEGIN="-- >>> gb_omarchy: power-button-menu >>>"
END="-- <<< gb_omarchy: power-button-menu <<<"

info() { printf '\033[1;34m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m>>\033[0m %s\n' "$*" >&2; }
fail() { printf '\033[1;31m!!\033[0m %s\n' "$*" >&2; exit 1; }

# 1. Sanity ------------------------------------------------------------------
[[ -f "$BINDINGS" ]] || fail "not found: $BINDINGS"
command -v omarchy-menu >/dev/null || fail "omarchy-menu not found"

dupes=$(grep -l '^Power Button$' /sys/class/input/event*/device/name 2>/dev/null | wc -l)
if [[ "$dupes" -lt 2 ]]; then
  warn "found $dupes 'Power Button' device(s), expected 2."
  warn "Your machine may not have the double-fire problem this patch fixes."
fi
info "Power Button input devices: $dupes"

# 2. Apply, idempotently -----------------------------------------------------
if grep -qF -- "$BEGIN" "$BINDINGS"; then
  info "Override block already present - skipping"
else
  cp -a "$BINDINGS" "$BINDINGS.bak.$(date +%s)"
  info "Backed up $BINDINGS"
  cat >> "$BINDINGS" <<EOF

$BEGIN
-- One physical power-button press emits KEY_POWER on BOTH ACPI devices
-- (PNP0C0C and LNXPWRBN), so the default bind fires twice and "toggle"
-- opens then instantly closes the menu. "summon" is idempotent.
hl.unbind("XF86PowerOff")
o.bind("XF86PowerOff", "Power menu", "omarchy-menu summon system", { locked = true })
$END
EOF
  info "Appended override block"
fi

# 3. Reload and verify -------------------------------------------------------
if command -v hyprctl >/dev/null && hyprctl version >/dev/null 2>&1; then
  info "Reloading Hyprland"
  hyprctl reload >/dev/null
  errors="$(hyprctl configerrors 2>/dev/null || true)"
  if [[ -n "$errors" && "$errors" != "no errors" ]]; then
    printf '%s\n' "$errors" >&2
    fail "Hyprland reported config errors"
  fi
  info "  configerrors: clean"
  n=$(hyprctl binds -j | grep -c '"key": "XF86PowerOff"' || true)
  info "  binds on XF86PowerOff: $n (expected 1)"
else
  info "Hyprland not running - applies at next login"
fi

cat <<'DONE'

Done. Tap the power button - the Omarchy system menu should open and stay open.

Undo with "make revert"
DONE
