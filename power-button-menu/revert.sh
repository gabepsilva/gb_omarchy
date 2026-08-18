#!/usr/bin/env bash
# gb_omarchy - restore Omarchy's stock power-button binding.
set -euo pipefail

BINDINGS="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/bindings.lua"
BEGIN="-- >>> gb_omarchy: power-button-menu >>>"
END="-- <<< gb_omarchy: power-button-menu <<<"

info() { printf '\033[1;34m::\033[0m %s\n' "$*"; }

if [[ -f "$BINDINGS" ]] && grep -qF -- "$BEGIN" "$BINDINGS"; then
  cp -a "$BINDINGS" "$BINDINGS.bak.$(date +%s)"
  sed -i "\|$BEGIN|,\|$END|d" "$BINDINGS"
  # drop the blank line the block was appended after
  awk '{ l[NR]=$0 }
       END { n=NR; while (n>0 && l[n] ~ /^[[:space:]]*$/) n--;
             for (i=1;i<=n;i++) print l[i] }' "$BINDINGS" > "$BINDINGS.tmp"
  mv "$BINDINGS.tmp" "$BINDINGS"
  info "Removed override block from $BINDINGS"
else
  info "No override block found in $BINDINGS"
fi

if command -v hyprctl >/dev/null && hyprctl version >/dev/null 2>&1; then
  hyprctl reload >/dev/null
  info "Reloaded - back to the stock 'omarchy-menu toggle system' bind."
  info "The power button will appear to do nothing again."
fi
