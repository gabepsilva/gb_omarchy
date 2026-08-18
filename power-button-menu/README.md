# gb_omarchy — power button opens the system menu

Makes a power-button tap actually show the Omarchy system menu.

| | Before | After |
|---|---|---|
| **Tap power button** | nothing visible | system menu opens and stays open |

Tested on **Lenovo Legion Pro 5 16ADR10** (`83LT`), Omarchy shell (Quickshell),
Hyprland with the lua config.

## Usage

```bash
make
make revert
```

`apply.sh` backs up `bindings.lua` (`*.bak.<timestamp>`), is idempotent, and
verifies `hyprctl configerrors` is clean before finishing.

## The bug

Omarchy's stock binding is correct and the whole input chain works:

```lua
o.bind("XF86PowerOff", "Power menu", "omarchy-menu toggle system", { locked = true })
```

The problem is that **this laptop exposes two ACPI power-button devices**, and
one physical press emits `KEY_POWER` on *both*:

```
PRESS DETECTED (acpi 29 -> 30)          <- one physical press
  event2  Power Button   code=116 (KEY_POWER) PRESS
  event2  Power Button   code=116 (KEY_POWER) rel
  event0  Power Button   code=116 (KEY_POWER) PRESS
  event0  Power Button   code=116 (KEY_POWER) rel
```

- `event0` → `PNP0C0C/button/input0` (control-method power button)
- `event2` → `LNXPWRBN/button/input0` (ACPI fixed-feature power button)

libinput registers both as keyboards, so Hyprland fires the bind twice, a few
milliseconds apart. `omarchy-menu toggle` opens the menu on the first fire and
closes it on the second — too fast to see.

## The fix

`summon` always opens and never closes, so a double fire is harmless:

```lua
hl.unbind("XF86PowerOff")
o.bind("XF86PowerOff", "Power menu", "omarchy-menu summon system", { locked = true })
```

`omarchy-menu` verbs: `toggle` (open, or close if open), `summon` (always
open), `close`, `refresh`, `ping`.

## How to confirm it on your own machine

Count the power-button devices — two means you have this problem:

```bash
grep -l '^Power Button$' /sys/class/input/event*/device/name | wc -l
```

Watch a real press end to end (ACPI counter plus every evdev device):

```bash
watch -n0.5 cat /sys/firmware/acpi/interrupts/ff_pwr_btn   # counts presses
sudo libinput debug-events | grep -i key                   # shows both fires
```

## Notes

- The stock bind's `locked = true` is preserved, so the menu still opens from
  the lock screen.
- `HandlePowerKey=ignore` in `/etc/systemd/logind.conf.d/10-ignore-power-button.conf`
  is what hands the key to Hyprland in the first place — leave it alone.
- This is unrelated to [`../suspend-instant-wake/`](../suspend-instant-wake/),
  which fixes a firmware GPIO bug on the same machine.
