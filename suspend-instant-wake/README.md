# gb_omarchy — instant wake after suspend

Stops the laptop resuming ~1 second after every suspend.

| | Before | After |
|---|---|---|
| **Time asleep** | ~1 s, then resumes | stays suspended |
| **Suspend attempts per boot** | 81 (a loop) | 3 (normal use) |

Tested on **Lenovo Legion Pro 5 16ADR10** (`83LT`), AMD Ryzen 9 8945HX,
BIOS `RLCN33WW`, kernel 7.1.8-arch1-3.

## Usage

```bash
make          # then reboot
make revert   # then reboot
```

`apply.sh` backs up `/etc/default/limine` (`*.bak.<timestamp>`), refuses to run
on machines without an `AMDI0030:00` GPIO controller, and is idempotent — it
also adopts a hand-added `gpiolib_acpi.ignore_interrupt` line if you already
applied the fix manually.

## Symptom

`hypridle` suspends, the machine wakes a second later, `hypridle` suspends
again — forever:

```
19:59:22  PM: suspend entry (deep)
19:59:33  Freezing user space processes completed
19:59:34  PM: suspend exit          <- 1 second later
```

## Diagnosis

```bash
cat /sys/power/pm_wakeup_irq          # -> 7
grep -E '^\s*7:' /proc/interrupts     # -> IR-IO-APIC 7-fasteoi pinctrl_amd
```

IRQ 7 is `pinctrl_amd`, the AMD GPIO controller. Everything else was ruled out
— every PCI bridge and USB controller reported `wakeup_count=0`, so it is not
USB, not the NIC, not a PCIe device:

```bash
for p in /sys/bus/pci/devices/*/power/wakeup; do
  d=$(dirname $(dirname $p)); [[ $(cat $p) == enabled ]] &&
    echo "$(basename $d) count=$(cat $d/power/wakeup_count)"
done
```

## Fix

The AMD GPIO controller raises a redundant interrupt that breaks the suspend
immediately. Tell gpiolib to ignore the offending pins:

```
gpiolib_acpi.ignore_interrupt=AMDI0030:00@2,AMDI0030:00@4
```

On Omarchy the bootloader is **Limine**, not GRUB, so this goes into
`/etc/default/limine` as another `KERNEL_CMDLINE[default]+=` line followed by
`limine-update`.

Pin numbers are **model-specific**. If `@2,@4` don't work on your machine:

```bash
sudo cat /sys/kernel/debug/gpio       # look for the interrupt pins
GB_GPIO_PINS='AMDI0030:00@N,AMDI0030:00@M' make
```

## Verify

```bash
grep -o 'gpiolib_acpi[^ ]*' /proc/cmdline   # parameter is live
sudo rtcwake -m mem -s 30                   # should stay down ~30 s
```

## Why not s2idle?

The obvious workaround — `echo s2idle > /sys/power/mem_sleep` — **cannot work
on this hardware**. It makes suspend fail outright:

```
amdgpu 0000:05:00.0: PM: pci_pm_suspend(): amdgpu_pmops_suspend [amdgpu] returns -22
PM: Some devices failed to suspend, or early wake event detected
```

`-22` is `-EINVAL`. This machine is S3-only:

- The iGPU is **Raphael** (`ATOM BIOS: 102-RAPHAEL-008`, PCI `1002:164E`) —
  the 8945HX is desktop Raphael silicon in a mobile package.
- **No `PNP0D80`** ACPI device — the firmware never advertises Low Power S0
  Idle.
- **No `AMDI000x`** device — `amd_pmc` exists as a module but has nothing to
  bind to.

So `amdgpu_acpi_is_s0ix_active()` is false (no s0ix on this silicon) and, under
`mem_sleep=s2idle`, `amdgpu_acpi_is_s3_active()` is false too. Both false means
amdgpu refuses the suspend, per the upstream patch
[*drm/amd: Fail the suspend sequence if the GPU doesn't use S3 or S0i3*](https://www.mail-archive.com/amd-gfx@lists.freedesktop.org/msg109322.html).

## References

- [Ubuntu bug #2137024](https://bugs.launchpad.net/ubuntu/+source/linux/+bug/2137024)
  — same model, same IRQ 7, this exact fix
- [Fedora: immediate wake from S3 (IRQ 7 / pinctrl_amd)](https://discussion.fedoraproject.org/t/immediate-wake-from-s3-sleep-when-hdmi-is-connected-irq-7-pinctrl-amd/179290)
- [Lenovo forums: Legion Pro 5 16ADR10 suspend immediately wakes up](https://forums.lenovo.com/t5/Ubuntu/Linux-on-Legion-Pro-5-16ADR10-System-Suspend-Sleep-Immediately-Wakes-Up/m-p/10015350)
- [Kernel docs: Debugging AMD Zen systems](https://docs.kernel.org/arch/x86/amd-debugging.html)
- [ArchWiki: Power management/Wakeup triggers](https://wiki.archlinux.org/title/Power_management/Wakeup_triggers)
