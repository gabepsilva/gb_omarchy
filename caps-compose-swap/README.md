# gb_omarchy — Caps Lock / Compose swap

Inverts Omarchy's default keyboard behaviour.

| | Omarchy default | After this patch |
|---|---|---|
| **Caps Lock key** | Compose (no LED) | **Caps Lock** (LED works) |
| **Both Shifts together** | Caps Lock | **Compose** |

## Usage

```bash
make
make revert
```

Both scripts back up every file they touch (`*.bak.<timestamp>`) and are
idempotent — safe to re-run.

## What it does

Omarchy ships `kb_options = "compose:caps,shift:both_capslock_cancel"` in
`/usr/share/omarchy/default/hypr/input.lua`. XKB has no stock option for
"Compose on both Shifts", so this repo adds one.

1. **`xkb/symbols/custom`** — defines `compose_both_shifts`, putting
   `Multi_key` on the shifted level of `<LFSH>` and `<RTSH>`.
2. **`xkb/rules/evdev`** — shadows the system rules file (libxkbcommon
   searches `~/.config/xkb` first), `!include`s all stock rules, then
   registers the option `custom:compose_both_shifts`.
3. **`~/.config/hypr/input.lua`** — appends a marker-delimited `hl.config`
   block setting `kb_options = "custom:compose_both_shifts"`.

`apply.sh` compiles the keymap with `xkbcli` *before* touching Hyprland, so a
broken keymap can never leave you without a keyboard.

## Why `TWO_LEVEL` and not `ALPHABETIC`

The stock `shift(lshift_both_capslock)` uses `type = "ALPHABETIC"`, which maps
**both** `Shift` and `Lock` to Level 2. That is correct for Caps Lock, but
wrong here: with Caps Lock engaged, a *lone* Shift press would land on Level 2
and fire Compose.

`TWO_LEVEL` maps only `Shift`, so Compose needs a genuine second Shift and
Shift keeps working normally while Caps Lock is on.

## Your ~/.XCompose still works

Same sequences, new trigger key:

```
BothShifts space n   → your name
BothShifts space e   → your email
BothShifts ' e       → é
BothShifts ~ a       → ã
BothShifts , c       → ç
BothShifts m h       → ❤️
```
