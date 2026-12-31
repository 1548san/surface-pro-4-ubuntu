# surface-pro-4-ubuntu-tuning

English | [简体中文](./README.zh-CN.md) | [日本語](./README.ja.md)

System configuration, hardware workarounds, and power tuning scripts for running Ubuntu (GNOME Wayland + `linux-surface`) on the **Microsoft Surface Pro 4**.

Developed and tested on a **Surface Pro 4 (Core m3-6Y30, 4 GB LPDDR3, 128 GB NVMe, Ubuntu 26.04 LTS, GNOME 50 Wayland, `linux-surface` 7.3)**. Power and GPU frequency scripts dynamically read hardware limits and also work on i5/i7 models.

## Overview

A stock Ubuntu installation on the Surface Pro 4 suffers from several hardware-specific issues:

- **Marvell 88W8897 (`mwifiex_pcie`) Wi-Fi** frequently hangs for 60–70 seconds after `s2idle` resume (`Timeout cmd id = 0x10` / `FW is in bad state`) when Wi-Fi power saving or PCIe ASPM L1.2 is enabled.
- **Realtek ALC298 audio** misreports the 3.5mm mic jack (`0x18`) as plugged in, disabling the internal microphone (`0x12`), and loses its BIOS-programmed pin/COEF state across `s2idle` suspend.
- **Internal stereo speakers** sound quiet and thin without the per-channel acoustic equalization applied by the Windows driver.
- **Standby battery drain** is high under `s2idle` (~15–30% overnight).
- **4 GB RAM** becomes constrained quickly when running modern browsers and Electron applications under default swap and background service settings.

This repository packages all fixes as standalone system drop-ins (`conf.d`, `udev`, `systemd`, `PipeWire`) with no extra background GUI applications.

## Before / After Summary

Measured on Surface Pro 4 (Core m3-6Y30, 4 GB RAM, Ubuntu 26.04 LTS):

| Item | Stock Ubuntu | Configured |
| :--- | :--- | :--- |
| Wi-Fi resume from `s2idle` | Firmware timeout (~60–70 s outage) | Clean `mwifiex_pcie` reload (~3–5 s reconnect) |
| Wi-Fi power save / ASPM L1.2 | `on` / `1` | `off` / `0` (`scan-rand-mac = no`) |
| Internal mic (`ALC298`) | Hijacked by `0x18`; clipped after suspend | Fixed via `alc298-surface.fw` + COEF restore hook |
| Speaker EQ | Raw flat ALSA output | PipeWire native 20-band independent L/R EQ |
| Memory compression | Disk swap or `lz4` (~2.25:1) | `zstd` zRAM (~3.4:1 measured) + KSM `smart_scan` |
| Kernel preemption / I/O boost | `PREEMPT_LAZY`, `hwp_dynamic_boost = 0` | `preempt=full`, `hwp_dynamic_boost = 1` |
| Network stack | TCP `cubic` + router plaintext DNS | TCP `BBR` + `fq` + `tcp_fastopen = 3` + DoT DNS |
| Enabled system services | 49+ units | 37 core units (0 failed), journal capped at 30M |
| Overnight standby drain | ~15–30% (`s2idle`) | ~0–2% (`suspend-then-hibernate`, 30 min delay) |

Full parameter and telemetry comparison: [English](./docs/BEFORE-AFTER-BENCHMARK.md) | [简体中文](./docs/BEFORE-AFTER-BENCHMARK.zh-CN.md) | [日本語](./docs/BEFORE-AFTER-BENCHMARK.ja.md)

## Power and Thermal Profiles

`power/auto-power-profile.sh` is triggered by `udev` on AC adapter events, a 60-second `systemd` timer, and `systemd-sleep` on resume:

| Parameter | AC Power | Battery (>= 20%) | Battery (< 20%) |
| :--- | :--- | :--- | :--- |
| `powerprofilesctl` | `performance` | `balanced` | `power-saver` |
| CPU governor / EPP | `performance` / `performance` | `powersave` / `balance_performance` | `powersave` / `power` |
| `intel_pstate/min_perf_pct` | `60` | `18` | `18` |
| `C8 / C9 / C10` idle states | Disabled | Enabled | Enabled |
| RAPL `PL1` (window) | `22 W` (`56 s`) | `7 W` (`28 s`) | `4.5 W` (`28 s`) |
| RAPL `PL2` | `25 W` | `15 W` | `8 W` |
| Intel GPU `gt_min_freq_mhz` / PM | `800 MHz` / `on` | `300 MHz` / `auto` | `300 MHz` / `auto` |
| PCIe ASPM policy | `performance` | `default` | `default` |

Hardware `PROCHOT` and `thermald` remain active at all times. Under light desktop load on AC, measured `x86_pkg_temp` is 37–39°C.

## Speaker Acoustic Equalization (PipeWire)

Instead of running a separate DSP daemon (such as EasyEffects), `audio/10-speaker-eq.conf` configures PipeWire's built-in `libpipewire-module-filter-chain`:

- `-4.5 dB` preamp (`0.5957`) to prevent digital clipping
- `65 Hz` (`Q = 0.707`) high-pass filter to protect the micro speakers
- Independent 20-band Left and Right peaking filters targeting `alsa_output.pci-0000_00_1f.3.analog-stereo`

Detailed architecture and manual setup: [English](./docs/SPEAKER-EQ-GUIDE.md) | [简体中文](./docs/SPEAKER-EQ-GUIDE.zh-CN.md) | [日本語](./docs/SPEAKER-EQ-GUIDE.ja.md)

## Installation

### Requirements

- Ubuntu 24.04 LTS or Ubuntu 26.04 LTS (GNOME Wayland)
- [`linux-surface`](https://github.com/linux-surface/linux-surface/wiki/Installation-and-Setup) kernel and `iptsd` installed
- Secure Boot disabled in Surface UEFI (only needed if you want hibernation)

### Step 1: Download and run the installer

Open Terminal and run the following commands as your **normal desktop user** (do not prefix `./install.sh` with `sudo`; the script will prompt for your password when needed):

```bash
sudo apt update && sudo apt install -y git
git clone https://github.com/1548san/surface-pro-4-ubuntu-tuning.git
cd surface-pro-4-ubuntu-tuning
./install.sh
```

The installer walks through 8 modules one by one. Press `Enter` to install a module, or type `n` to skip it. To install all standard modules automatically without prompts:

```bash
./install.sh --all
```

Required packages (`systemd-zram-generator`, `intel-media-va-driver-non-free`), PipeWire default speaker EQ routing, and GNOME 46–50 extensions are configured automatically.

### Step 2: Reboot and verify

```bash
sudo reboot
```

After rebooting, you can confirm the core changes are active:

```bash
zramctl                                           # zstd zRAM active
wpctl status | grep -A 5 "Sinks:"                 # Surface Pro 4 Speaker EQ set as default
iw dev $(nmcli -t -f DEVICE,TYPE dev | awk -F: '$2=="wifi"{print $1;exit}') get power_save
```

### Optional flags

Disabled by default; pass them to `./install.sh` if needed:

- `--setup-hibernate`: Creates a 4.5 GB zero-filled `/swap.img` and enables 30-minute `suspend-then-hibernate` (`dracut` or `initramfs-tools`).
- `--enable-mitigations-off`: Appends `mitigations=off` to GRUB (reduces Skylake mitigation overhead; lowers side-channel isolation).
- `--disable-auto-updates`: Disables APT periodic upgrades and runs `snap refresh --hold=forever`.

### Uninstall

```bash
./uninstall.sh
sudo reboot
```

## Repository Structure

```text
.
├── install.sh                 # Modular installer
├── uninstall.sh               # Rollback script
├── wifi/                      # Marvell 88W8897 NetworkManager, modprobe, udev & sleep hook
├── audio/                     # ALC298 firmware patch, COEF save/restore & PipeWire 20-band EQ
├── touch/                     # iptsd tuning & raw IPTS libinput ignore rule
├── power/                     # Power button daemon, 3-tier RAPL/GPU/C-state script & hibernate
├── system/                    # zRAM, KSM, sysctl, BBR, DoT DNS, i915, NVMe & Chrome policy
├── screenshot/                # Dock launcher triggering native GNOME Screenshot via uinput
├── gnome-extensions/          # anim-speed, sysmon-desktop (CPU/W/RAM), osk-toggle, osk-no-autocap
└── docs/                      # Trilingual Before/After reports & Speaker EQ guides
```

## License

MIT License. See [LICENSE](./LICENSE).

*Surface*, *Windows*, and *Dolby* are trademarks of their respective owners. This repository distributes only original scripts, configuration files, and numeric EQ curves.
