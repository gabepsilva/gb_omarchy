#!/usr/bin/env bash
# gb_omarchy - stop the machine waking ~1s after every suspend
#
# Lenovo Legion Pro 5 16ADR10 (AMD Ryzen 9 8945HX, Raphael iGPU): the AMDI0030
# GPIO controller raises a spurious interrupt that immediately breaks S3, so
# the laptop suspends and resumes in a loop. Tell gpiolib to ignore the pins.
#
# Run "make revert" to undo.

set -euo pipefail

LIMINE_CONF="/etc/default/limine"
BEGIN="# >>> gb_omarchy: suspend-instant-wake >>>"
END="# <<< gb_omarchy: suspend-instant-wake <<<"
PINS="${GB_GPIO_PINS:-AMDI0030:00@2,AMDI0030:00@4}"
PARAM="gpiolib_acpi.ignore_interrupt=$PINS"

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

# 1. Hardware sanity ---------------------------------------------------------
info "Checking hardware"

[[ -d /sys/bus/acpi/devices/AMDI0030:00 ]] ||
  fail "no AMDI0030:00 ACPI device - this patch does not apply to this machine"
info "  AMDI0030:00 GPIO controller present"

model="$(cat /sys/class/dmi/id/product_version 2>/dev/null || echo unknown)"
if [[ "$model" == *16ADR10* ]]; then
  info "  model: $model (exact match)"
else
  warn "model is '$model', not a Legion Pro 5 16ADR10."
  warn "The pin numbers ($PINS) are per-model and may be wrong for yours."
  warn "Override with: GB_GPIO_PINS='AMDI0030:00@N,...' make"
fi

if [[ -r /sys/power/mem_sleep ]] && ! grep -q '\[deep\]' /sys/power/mem_sleep; then
  warn "mem_sleep is '$(cat /sys/power/mem_sleep)' - this fix targets deep/S3."
fi

# 2. Bootloader sanity -------------------------------------------------------
[[ -f "$LIMINE_CONF" ]] || fail "not found: $LIMINE_CONF (is this a Limine system?)"
command -v limine-update >/dev/null || fail "limine-update not found"

# 3. Apply, idempotently -----------------------------------------------------
if grep -qF -- "$BEGIN" "$LIMINE_CONF" && grep -qF -- "$PARAM" "$LIMINE_CONF"; then
  info "Already applied with these pins - nothing to change"
else
  $SUDO cp -a "$LIMINE_CONF" "$LIMINE_CONF.bak.$(date +%s)"
  info "Backed up $LIMINE_CONF"

  tmp="$(mktemp)"
  strip_patch "$LIMINE_CONF" > "$tmp"

  {
    printf '\n%s\n' "$BEGIN"
    echo '# Spurious AMDI0030 GPIO interrupt wakes this laptop ~1s into S3.'
    echo '# Pin numbers are model-specific; see README.md.'
    printf 'KERNEL_CMDLINE[default]+=" %s"\n' "$PARAM"
    printf '%s\n' "$END"
  } >> "$tmp"

  $SUDO install -Dm644 "$tmp" "$LIMINE_CONF"
  rm -f "$tmp"
  info "Added $PARAM"
fi

# 4. Regenerate boot entries -------------------------------------------------
info "Running limine-update"
$SUDO limine-update >/dev/null || fail "limine-update failed"

if grep -rqF -- "$PARAM" /boot/limine.conf 2>/dev/null; then
  info "  parameter present in /boot/limine.conf"
else
  warn "could not confirm the parameter in /boot/limine.conf - check it by hand"
fi

# 5. Report ------------------------------------------------------------------
if grep -qF -- "$PARAM" /proc/cmdline; then
  info "Already active in the running kernel"
else
  cat <<'DONE'

Done - reboot to activate.

After rebooting, verify:

    grep -o 'gpiolib_acpi[^ ]*' /proc/cmdline     # parameter is live
    sudo rtcwake -m mem -s 30                     # should stay down ~30s

If it still wakes after ~1s, the pin numbers are wrong for your machine:

    sudo cat /sys/kernel/debug/gpio               # find the interrupt pins
    GB_GPIO_PINS='AMDI0030:00@N,AMDI0030:00@M' make

Undo with "make revert"
DONE
fi
