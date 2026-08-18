# gb_omarchy

Personal [Omarchy](https://omarchy.org) patches for a Lenovo Legion Pro 5 16ADR10.

## Patches

| Patch | What it fixes |
|---|---|
| [`caps-compose-swap`](caps-compose-swap/) | Caps Lock acts as Caps Lock (LED works); Compose moves to both Shifts together |
| [`suspend-instant-wake`](suspend-instant-wake/) | Laptop woke ~1s after every suspend — a spurious AMDI0030 GPIO interrupt broke S3 |
| [`power-button-menu`](power-button-menu/) | Power button did nothing — two ACPI buttons fired the bind twice, toggling the menu shut |

Each folder has its own `README.md` with the full diagnosis.

## Usage

```bash
make all                        # apply everything
make power-button-menu          # apply one
make power-button-menu REVERT=1 # undo one
make revert                     # undo everything
make                            # list targets
```

`suspend-instant-wake` changes the kernel cmdline — reboot after applying.
The other two take effect immediately.

Every patch backs up what it touches as `*.bak.<timestamp>` and is safe to re-run.
