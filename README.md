# Surface Pro 4 Ubuntu Tuning & Hardware Fixes

<p align="center">
  <b>English</b> | <a href="./README.zh-CN.md">简体中文</a> | <a href="./README.ja.md">日本語</a>
</p>

A complete, modular, battle-tested Ubuntu (GNOME Wayland + `linux-surface`) optimization suite for the **Microsoft Surface Pro 4** (especially the 4 GB RAM / Core m3-6Y30 fanless model, and compatible with i5/i7 variants).

It fixes the notorious Surface Pro 4 Linux hardware bugs (Wi-Fi dying after suspend, Realtek ALC298 mic dying after suspend or hijacked by phantom 3.5mm jack sense, tinny speakers without Windows Dolby tuning, overnight `s2idle` battery drain) and unlocks dramatic responsiveness and 4 GB multitasking gains with **zero bloated background apps**.

---

## Highlights & Estimated Gains vs Stock Ubuntu

| Area | Plugged-In (AC Max) | On Battery (Balanced) | Key Optimizations |
| :--- | :---: | :---: | :--- |
| **Wi-Fi Reliability** | Rock-solid | Rock-solid | Marvell 88W8897 powersave off (`zz-` priority), `disable_auto_ds=1`, PCIe ASPM L1.2 off, `systemd-sleep` reload hook |
| **Audio & Mic** | Full stereo + EQ | Full stereo + EQ | ALC298 `0x18` phantom jack fix (`alc298-surface.fw`), BIOS COEF save/restore across suspend, **native PipeWire 20-band L/R Speaker EQ** |
| **UI / Touch Snappiness** | **+40% – +60%** | **+25% – +35%** | `preempt=full`, `hwp_dynamic_boost=1`, `iptsd` tuning, GPU `800 MHz` floor on AC, `C8–C10` off on AC, `0.6x` animation speed |
| **4 GB Multitasking** | **+60% – +100%** | **+60% – +100%** | `zstd` zRAM (~3.4:1 compression), Linux KSM (`smart_scan` + `MemoryKSM=yes`), MGLRU, `vfs_cache_pressure=50`, Chrome Memory Saver |
| **Video Playback (VA-API)** | **-40% – -60% CPU** | **-40% – -60% CPU** | Intel `iHD` + `i915` FBC/HuC + Chrome Wayland zero-copy VA-API |
| **Overnight Standby Drain** | — | **-70% – -90% drain** | `suspend-then-hibernate` (30 min fast wake → disk hibernate) |

---

## Three-Tier Automatic Power & Hardware Profile

Handled automatically on AC plug/unplug, battery tick, and resume via `power/auto-power-profile.sh`:

| Setting | Plugged In (Max) | Battery ≥ 20% (Race-to-Idle) | Battery < 20% (Saver) |
| :--- | :--- | :--- | :--- |
| **Power Profile** | `performance` | `balanced` | `power-saver` |
| **CPU Governor / EPP** | `performance` / `performance` | `powersave` / `balance_performance` | `powersave` / `power` |
| **CPU Min Perf Floor** | **60%** | 18% | 18% |
| **Deep Idle (`C8/C9/C10`)** | **Disabled** (low latency) | Enabled (power saving) | Enabled (power saving) |
| **RAPL Sustained (`PL1`)** | **22 W (56s)** | **7 W (28s)** | **4.5 W (28s)** |
| **RAPL Burst (`PL2`)** | **25 W** | **15 W** | **8 W** |
| **Intel GPU Min Freq / PM** | **800 MHz / `on`** | 300 MHz / `auto` | 300 MHz / `auto` |
| **PCIe ASPM Policy** | **`performance`** | `default` | `default` |

> Hardware `PROCHOT` and `thermald` always remain active to keep temperatures completely safe.

---

## Reproducing Windows Dolby-Style Speaker Audio on Linux

Out of the box, Linux outputs flat, quiet, tinny sound through the tiny front-facing Surface Pro 4 stereo speakers because Windows applies hardware-calibrated **Dolby Audio (DAX2)** equalization.

This repo includes a **zero-dependency, zero-extra-RAM PipeWire native `filter-chain`** (`audio/10-speaker-eq.conf`) with:
- `-4.5 dB` anti-clipping preamp (`0.5957`)
- `65 Hz` (`Q = 0.707`) sub-bass protection high-pass filter
- Independent **20-band Left + 20-band Right** acoustic peaking EQ tuned specifically for the Surface Pro 4 chassis

📖 **Read the full technical guide & reproduction walkthrough:** [Speaker EQ Guide (English)](./docs/SPEAKER-EQ-GUIDE.md) | [中文指南](./docs/SPEAKER-EQ-GUIDE.zh-CN.md) | [日本語ガイド](./docs/SPEAKER-EQ-GUIDE.ja.md)

---

## Repository Structure

```text
.
├── install.sh                 # Modular interactive/CLI installer
├── uninstall.sh               # Clean rollback script
├── wifi/                      # Marvell 88W8897 powersave, ASPM L1.2 & sleep hook
├── audio/                     # Realtek ALC298 jack/suspend COEF fix + PipeWire 20-band EQ
├── touch/                     # iptsd tuning & raw IPTS ignore rule
├── power/                     # Short/long power button, 3-tier RAPL/GPU/C-state, hibernate
├── system/                    # zRAM zstd, KSM, sysctl, BBR, DoT DNS, i915 FBC/HuC, Chrome policy
├── screenshot/                # Dock 1-tap native GNOME Screenshot button (uinput PrtSc)
├── gnome-extensions/          # anim-speed, sysmon-desktop (with live W), osk-toggle, osk-no-autocap
└── docs/                      # Trilingual Speaker EQ reproduction guides
```

---

## Quick Start

### Prerequisites
1. Install Ubuntu (tested on **Ubuntu 26.04 LTS / GNOME 50 Wayland**, compatible with Ubuntu 24.04+).
2. Install the [`linux-surface`](https://github.com/linux-surface/linux-surface) kernel, `iptsd`, `libwacom-surface`, and `intel-media-va-driver-non-free`.
3. Disable Secure Boot in Surface UEFI if you want hibernation (`suspend-then-hibernate`).

### Install

```bash
git clone https://github.com/1548san/surface-pro-4-ubuntu-tuning.git
cd surface-pro-4-ubuntu-tuning

# Interactive modular install (recommended)
./install.sh

# Or install all standard modules non-interactively
./install.sh --all
```

Optional aggressive flags (off by default unless explicitly chosen):
- `--enable-mitigations-off`: Adds `mitigations=off` to GRUB (recovers ~10–15% CPU on 6th-gen Skylake; reduces Spectre/Meltdown isolation).
- `--disable-auto-updates`: Disables APT unattended-upgrades and holds Snap automatic refreshes (`snap refresh --hold=forever`).
- `--setup-hibernate`: Creates a contiguous 4.5 GB zero-filled `/swap.img` and configures `resume` + `suspend-then-hibernate` (30 min delay).

### Uninstall / Rollback

```bash
./uninstall.sh
```

---

## Disclaimer & License

- Tested thoroughly on **Surface Pro 4 (Core m3-6Y30, 4 GB RAM, Ubuntu 26.04 LTS, `linux-surface` 7.3)**. Power limits and GPU min clocks automatically clamp to your device's hardware ceiling so it also works safely on **i5 / i7** Surface Pro 4 units.
- *Surface*, *Windows*, and *Dolby* are trademarks of their respective owners. This repository contains only original open-source scripts, system configurations, and numeric acoustic EQ curves — no proprietary binaries or firmware files are distributed.
- Licensed under the [MIT License](./LICENSE).
