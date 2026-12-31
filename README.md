<div align="center">

# Surface Pro 4 Ubuntu Tuning & Hardware Fixes

**Turn a 4 GB Surface Pro 4 on Ubuntu into a snappy, cool, zero-bloat daily driver.**

[![Hardware](https://img.shields.io/badge/Hardware-Surface%20Pro%204%20(m3%20%2F%20i5%20%2F%20i7)-0078D4?style=flat-square)](https://github.com/linux-surface/linux-surface)
[![OS](https://img.shields.io/badge/Ubuntu-24.04%20%2F%2026.04%20GNOME%20Wayland-E95420?style=flat-square)](https://ubuntu.com/)
[![Audio](https://img.shields.io/badge/Audio-PipeWire%2020--Band%20Speaker%20EQ-2ea44f?style=flat-square)](./docs/SPEAKER-EQ-GUIDE.md)
[![License](https://img.shields.io/badge/License-MIT-blue?style=flat-square)](./LICENSE)

**English** · [简体中文](./README.zh-CN.md) · [日本語](./README.ja.md)

</div>

---

## At a Glance — What It Does & How Much Faster It Feels

> [!TIP]
> **Built for real hardware, zero extra bloatware.** Everything runs natively through Linux kernel sysfs, systemd, udev, and PipeWire — no heavy GUI daemons eating your 4 GB RAM.

- **+45% – +70% Overall Snappiness** — `preempt=full`, `hwp_dynamic_boost=1`, `800 MHz` GPU floor & `C8–C10` disabled on AC, `0.6x` fast GNOME animations
- **+60% – +100% 4 GB Multitasking Headroom** — `zstd` zRAM (**~3.4:1** compression) + Linux KSM (`smart_scan`) + MGLRU + Chrome Memory Saver
- **Wi-Fi & Mic Completely Fixed** — Wi-Fi wakes in **~3 s** (instead of crashing 60–70 s); Realtek ALC298 internal mic fixed across reboots & sleep
- **Windows Dolby-Style Speaker Sound (0 MB RAM)** — Native PipeWire **20-band independent L/R EQ** (`-4.5 dB` preamp + `65 Hz` HPF)
- **-70% – -90% Overnight Standby Drain** — Automatic 30-min `suspend-then-hibernate` (fast wake → zero-drain disk hibernate)

---

## Before vs After Comparison

| Area | Stock Ubuntu | After This Suite | Estimated Gain |
| :--- | :--- | :--- | :---: |
| **Wi-Fi Suspend / Wake** | Firmware crash (`~60–70 s` dead) | Safe `pre/post` reload, powersave & ASPM L1.2 off | **Reconnects in ~3 s** |
| **Built-in Mic (ALC298)** | Hijacked by phantom jack / `±32768` static after sleep | `alc298-surface.fw` + BIOS COEF save/restore | **100% Reliable** |
| **Speaker Audio** | Flat, quiet, tinny ALSA output | Native PipeWire 20-band L/R EQ (0 extra apps) | **Full, Clear Sound** |
| **UI / Touch / Animations** | `PREEMPT_LAZY`, GPU `300 MHz`, `1.0x` anim | `preempt=full`, AC GPU `800 MHz`, `C8–C10` off, `0.6x` | **+40% – +60% (AC)** |
| **App Launch Speed** | `hwp_dynamic_boost=0`, `vfs_cache_pressure=100` | `hwp_dynamic_boost=1`, AC `performance`, `vfs=50` | **+25% – +40%** |
| **4 GB Multitasking** | Disk swap / `lz4`, 49+ background services | `zstd` zRAM (3.4:1) + KSM + 37 core services | **+60% – +100%** |
| **1080p Video Playback** | Heavy CPU software decode | Intel `iHD` + `i915` FBC/HuC + zero-copy VA-API | **-40% – -60% CPU** |
| **Overnight Standby** | `s2idle` drains ~15–30% overnight | 30-min `suspend-then-hibernate` | **-70% – -90% Drain** |

📊 **Detailed side-by-side hardware & telemetry report:** [English](./docs/BEFORE-AFTER-BENCHMARK.md) · [简体中文](./docs/BEFORE-AFTER-BENCHMARK.zh-CN.md) · [日本語](./docs/BEFORE-AFTER-BENCHMARK.ja.md)

---

## Automatic 3-Tier Power & Hardware Profile

Switches live on AC plug/unplug, battery tick, and resume (`power/auto-power-profile.sh`):

| Setting | Plugged In (AC Max) | Battery ≥ 20% (Race-to-Idle) | Battery < 20% (Saver) |
| :--- | :--- | :--- | :--- |
| **Power Profile** | `performance` | `balanced` | `power-saver` |
| **CPU Governor / EPP** | `performance` / `performance` | `powersave` / `balance_performance` | `powersave` / `power` |
| **CPU Min Floor** | **60%** | 18% | 18% |
| **Deep Idle (`C8/C9/C10`)** | **Disabled** (low latency) | Enabled | Enabled |
| **RAPL Sustained (`PL1`)** | **22 W (56s)** | **7 W (28s)** | **4.5 W (28s)** |
| **RAPL Burst (`PL2`)** | **25 W** | **15 W** | **8 W** |
| **Intel GPU Min / PM** | **800 MHz / `on`** | 300 MHz / `auto` | 300 MHz / `auto` |
| **PCIe ASPM Policy** | **`performance`** | `default` | `default` |

> [!NOTE]
> Hardware `PROCHOT` thermal protection and `thermald` always stay active. Measured light desktop temperature in AC Max mode on fanless Core m3-6Y30 is **37–39°C**.

---

## Reproducing Windows-Quality Speaker Audio (Zero Bloat)

Linux sends a flat signal to the Surface Pro 4's asymmetrical micro speakers. Instead of installing EasyEffects (~400 MB of Qt/KF6 packages), `audio/10-speaker-eq.conf` runs directly inside PipeWire (`libpipewire-module-filter-chain`) with **-4.5 dB preamp → 65 Hz HPF → independent Left & Right 20-band peaking EQ**.

📖 **Full step-by-step guide:** [Speaker EQ Guide (English)](./docs/SPEAKER-EQ-GUIDE.md) · [简体中文指南](./docs/SPEAKER-EQ-GUIDE.zh-CN.md) · [日本語ガイド](./docs/SPEAKER-EQ-GUIDE.ja.md)

---

## Quick Start

### Prerequisites
1. Ubuntu desktop (**tested on Ubuntu 26.04 LTS / GNOME 50 Wayland**, compatible with Ubuntu 24.04+).
2. [`linux-surface`](https://github.com/linux-surface/linux-surface) kernel, `iptsd`, `libwacom-surface`, and `intel-media-va-driver-non-free`.
3. Secure Boot disabled in Surface UEFI (only required if enabling hibernation).

### Install

```bash
git clone https://github.com/1548san/surface-pro-4-ubuntu-tuning.git
cd surface-pro-4-ubuntu-tuning

# Interactive modular install (recommended)
./install.sh

# Or install all standard modules at once
./install.sh --all
```

Optional flags (opt-in only):
- `--setup-hibernate` — Creates a 4.5 GB zero-filled `/swap.img` and enables 30-min `suspend-then-hibernate`
- `--enable-mitigations-off` — Adds `mitigations=off` to GRUB (~10–15% CPU recovery on 6th-gen Skylake)
- `--disable-auto-updates` — Stops APT unattended upgrades & holds Snap refreshes (`snap refresh --hold=forever`)

### Rollback / Uninstall

```bash
./uninstall.sh
```

---

## Repository Layout

```text
.
├── install.sh / uninstall.sh   # Modular installer & full rollback script
├── wifi/                       # Marvell 88W8897 powersave, ASPM L1.2 & suspend reload
├── audio/                      # Realtek ALC298 jack/COEF fix + PipeWire 20-band L/R EQ
├── touch/                      # iptsd tuning & raw IPTS ignore rule
├── power/                      # Short/long power button, 3-tier RAPL/GPU/C-state, hibernate
├── system/                     # zRAM zstd, KSM, sysctl, BBR, DoT DNS, i915, Chrome policy
├── screenshot/                 # 1-tap Dock native GNOME Screenshot button (uinput PrtSc)
├── gnome-extensions/           # anim-speed (0.6x), sysmon-desktop (CPU+W+RAM), OSK helpers
└── docs/                       # Trilingual Before/After Reports & Speaker EQ Guides
```

---

## Disclaimer & License

- Validated on **Surface Pro 4 (Core m3-6Y30, 4 GB RAM, Ubuntu 26.04 LTS, `linux-surface` 7.3)**; auto-clamps GPU max clocks for safe use on **i5 / i7** models too.
- *Surface*, *Windows*, and *Dolby* are trademarks of their respective owners. Only original open-source scripts, configs, and numeric EQ curves are distributed here.
- Licensed under [MIT](./LICENSE).
