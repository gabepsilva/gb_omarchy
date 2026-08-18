#!/usr/bin/env bash
# gb_omarchy - remove the AMDI0030 GPIO wake workaround from the kernel cmdline.
set -euo pipefail

LIMINE_CONF="/etc/default/limine"
BEGIN="# >>> gb_omarchy: suspend-instant-wake >>>"
END="# <<< gb_omarchy: suspend-instant-wake <<<"

info() { printf '\033[1;34m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m>>\033[0m %s\n' "$*" >&2; }
fail() { printf '\033[1;31m!!\033[0m %s\n' "$*" >&2; exit 1; }

SUDO=""
[[ $EUID -eq 0 ]] || SUDO="sudo"

# Strip our block, a hand-added unmarked line, and trailing blank lines.
strip_patch() {
  sed -e "\|$BEGIN|,\|$END|d" \
      -e '/^KERNEL_CMDLINE.*gpiolib_acpi\.ignore_interrupt/d' "$1" |
  awk '{ l[NR]=$0 }
       END { n=NR; while (n>0 && l[n] ~ /^[[:space:]]*$/) n--;
             for (i=1;i<=n;i++) print l[i] }'
}

[[ -f "$LIMINE_CONF" ]] || fail "not found: $LIMINE_CONF"

if grep -qE 'gpiolib_acpi\.ignore_interrupt' "$LIMINE_CONF"; then
  $SUDO cp -a "$LIMINE_CONF" "$LIMINE_CONF.bak.$(date +%s)"
  tmp="$(mktemp)"
  strip_patch "$LIMINE_CONF" > "$tmp"
  $SUDO install -Dm644 "$tmp" "$LIMINE_CONF"
  rm -f "$tmp"
  info "Removed the workaround from $LIMINE_CONF"

  info "Running limine-update"
  $SUDO limine-update >/dev/null || fail "limine-update failed"
else
  info "No workaround found in $LIMINE_CONF"
fi

warn "Reboot to take effect - the laptop will resume waking ~1s after suspend."
