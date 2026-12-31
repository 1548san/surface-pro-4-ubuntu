# Surface Pro 4 Ubuntu Speed & Touch Optimization

English | [简体中文](./README.zh-CN.md) | [日本語](./README.ja.md)

Improve runtime speed, responsiveness, and tablet usability for **Ubuntu (GNOME Wayland + `linux-surface`)** on the **Microsoft Surface Pro 4**, alongside Wi-Fi, microphone, and speaker EQ fixes. The core speed, low-RAM, and touch-UX optimizations also apply to other similarly configured 4 GB touch tablets.

Built and tested on a **Surface Pro 4 (Core m3-6Y30, 4 GB RAM, 128 GB NVMe, Ubuntu 26.04 LTS, GNOME 50 Wayland, `linux-surface` 7.3)**. Also supports **Ubuntu 24.04 LTS (GNOME 46)** and **i5 / i7** Surface Pro 4 models, and its low-RAM, GNOME tablet UX, networking, and service-trimming modules work on **most other 4 GB RAM Ubuntu touch tablets and 2-in-1 devices** (see [Compatibility with Other 4 GB Touch Tablets](#compatibility-with-other-4-gb-touch-tablets)).

## What This Fixes & Expected Gains

Measured on a 4 GB Core m3-6Y30 Surface Pro 4 compared against a stock Ubuntu installation:

| Area | Improvement | What Changes in Daily Use |
| :--- | :--- | :--- |
| **UI, touch & scrolling** | **+40% to +60%** | `preempt=full`, `800 MHz` AC GPU floor, no C8–C10 wake lag on AC, `0.6x` animations |
| **App launch speed** | **+25% to +40%** | `hwp_dynamic_boost=1`, AC `performance` governor, `vfs_cache_pressure=50`, NVMe tuning |
| **4 GB RAM multitasking** | **+60% to +100%** | `zstd` zRAM (~3.4:1 compression), KSM page deduplication, Chrome Memory Saver, trimmed daemons |
| **CPU sustained output** | **+15% to +25%** (AC) | AC power limit raised to `22 W` / `25 W` (`56 s` window); optional `mitigations=off` |
| **1080p video CPU load** | **-40% to -60%** | Intel `iHD` VA-API hardware decode, `i915` FBC/HuC, Chrome Wayland zero-copy video |
| **Overnight standby drain** | **-70% to -90%** | Drops from ~15–30% (`s2idle`) to ~0–2% via 30-min `suspend-then-hibernate` |
| **Wi-Fi after sleep** | **60–70 s hang -> 3–5 s** | Disables `mwifiex` powersave & ASPM L1.2; cleanly reloads driver across sleep |
| **Mic & speakers** | **Broken -> Windows-grade** | Fixes ALC298 phantom jack & suspend noise; adds PipeWire native 20-band stereo EQ |

Full parameter and telemetry report: [English](./docs/BEFORE-AFTER-BENCHMARK.md) | [简体中文](./docs/BEFORE-AFTER-BENCHMARK.zh-CN.md) | [日本語](./docs/BEFORE-AFTER-BENCHMARK.ja.md)

## Quick Start

### Requirements

- Ubuntu 24.04 LTS or Ubuntu 26.04 LTS (GNOME Wayland)
- [`linux-surface`](https://github.com/linux-surface/linux-surface/wiki/Installation-and-Setup) kernel and `iptsd` installed
- Secure Boot disabled in Surface UEFI (only required for hibernation)

### Option A: Standard Terminal Install

Open Terminal as your **normal desktop user** (do **not** run `sudo ./install.sh`; the script asks for your password when needed):

```bash
sudo apt update && sudo apt install -y git
git clone https://github.com/1548san/surface-pro-4-ubuntu.git
cd surface-pro-4-ubuntu

# Choose modules interactively (press Enter to accept, n to skip)
./install.sh

# Or apply the exact 1:1 reference configuration in one step
./install.sh --full
```

Then reboot once:

```bash
sudo reboot
```

Install flags:

- `./install.sh --all`: Installs all standard modules (1–7) non-interactively without touching swap, CPU mitigations, or system auto-updates.
- `./install.sh --full`: Applies the **exact 1:1 reference setup** (`--all` + `--setup-hibernate` + `--enable-mitigations-off` + `--disable-auto-updates`).
- Individual optional flags:
  - `--setup-hibernate`: Creates a 4.5 GB zero-filled `/swap.img` and configures 30-minute `suspend-then-hibernate` (`dracut` or `initramfs-tools`).
  - `--enable-mitigations-off`: Appends `mitigations=off` to GRUB (reduces Skylake mitigation overhead; lowers side-channel isolation).
  - `--disable-auto-updates`: Disables APT periodic upgrades and holds Snap refreshes (`snap refresh --hold=forever`).

Missing dependencies (`systemd-zram-generator`, `intel-media-va-driver-non-free`), PipeWire default speaker EQ routing, sudoers for the Dock Screenshot button, and GNOME 46–50 extensions are configured automatically.

### Option B: One-Click Setup with an AI Agent

If you use a local AI agent (Antigravity, Claude Code, Codex CLI, Gemini CLI, or Cursor) on your Surface Pro 4, you can have it inspect your hardware, handle any unit-specific differences (such as touchscreen revision or `noatime` in `/etc/fstab`), run the setup, and verify every subsystem automatically.

Use the ready-to-paste prompt in:
[AI Agent 1:1 Reproduction Guide (English)](./docs/AI-AGENT-PROMPT.md) | [简体中文](./docs/AI-AGENT-PROMPT.zh-CN.md) | [日本語](./docs/AI-AGENT-PROMPT.ja.md)

### Verify After Reboot

```bash
zramctl                                           # zstd zRAM active
wpctl status | grep speaker_eq_sink               # * marks Surface Pro 4 Speaker EQ as default
iw dev $(nmcli -t -f DEVICE,TYPE dev | awk -F: '$2=="wifi"{print $1;exit}') get power_save
```

### Uninstall

To roll back all configuration files, services, and GNOME settings to Ubuntu defaults:

```bash
./uninstall.sh
sudo reboot
```

## Compatibility with Other 4 GB Touch Tablets

Most of the system, memory, and GNOME tablet-UX optimizations in this repository are **not tied to the Surface Pro 4** and can be applied to other 4 GB RAM Ubuntu GNOME Wayland tablets or 2-in-1s (such as Surface Go, Surface Pro 3/5/6/7, Lenovo Miix/ThinkPad X1 Tablet, Dell Latitude 2-in-1, Chuwi, etc.) by running `./install.sh` interactively and selecting only the applicable modules:

| Module | Scope | Other 4 GB Tablets / 2-in-1s | Notes |
| :--- | :--- | :--- | :--- |
| **5/8 System, Low-RAM & Net** | Universal | **Recommended (`Y`)** | `zstd` zRAM, KSM, low-RAM `sysctl`, `preempt=full`, TCP BBR, DoT DNS, NVMe tuning, Chrome Wayland & Memory Saver. (`i915-surface.conf` applies to Intel iGPUs only; harmless on non-Intel.) |
| **6/8 GNOME Tablet UX & Extensions** | Universal | **Recommended (`Y`)** | `0.6x` animations, desktop CPU/Watt/RAM card, top-bar OSK toggle, OSK no-autocap, HiDPI scaling, Dock native Screenshot button. |
| **7/8 Service Trimming** | Universal | **Recommended (`Y`)** | Disables unused cloud/VM/indexing daemons and caps `journald` to 30M; works on any Ubuntu desktop. |
| **8/8 `suspend-then-hibernate`** | Universal (4 GB RAM) | **Usable (`Y`)** | Works on any Ubuntu machine with Secure Boot disabled; adjust `/swap.img` size if RAM > 4 GB. |
| **4/8 Power Button & Auto Power** | Intel laptops/tablets | **Optional (check CPU)** | `auto-power-profile.sh` requires Intel `intel_pstate` / `intel-rapl:0` / Intel iGPU; review `PL1`/`PL2` watts for your CPU TDP. Power button script falls back to generic `Power Button`. |
| **1/8 Wi-Fi (`mwifiex_pcie`)** | Marvell 88W8897 only | **Skip (`n`)** | Only for devices with Marvell `11ab:2b38` (Surface Pro 4/5/6, Surface Book 1/2). Do not use for Intel/Realtek/Qualcomm Wi-Fi. |
| **2/8 Audio (`ALC298` + EQ)** | Surface Pro 4 only | **Skip (`n`)** | Pin patch (`10EC:108A`), HDA COEF restore, and speaker EQ curve are tuned specifically for Surface Pro 4 hardware. |
| **3/8 Touchscreen (`iptsd`)** | Surface IPTS only | **Skip (`n`)** | Only for Surface devices using `iptsd`; standard HID/I2C touchscreens do not use this module. |

## Automatic Power and Thermal Profiles

`power/auto-power-profile.sh` switches automatically on AC plug/unplug (`udev`), every 60 seconds (`systemd` timer), and on resume (`systemd-sleep`):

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

Hardware `PROCHOT` and `thermald` remain active at all times. Under light desktop load on AC, measured `x86_pkg_temp` on Core m3-6Y30 is 37–39°C.

## Speaker Acoustic Equalization (PipeWire)

Instead of running a heavy external DSP app (such as EasyEffects), `audio/10-speaker-eq.conf` uses PipeWire's built-in `libpipewire-module-filter-chain` with zero extra dependencies:

- `-4.5 dB` preamp (`0.5957`) to prevent digital clipping
- `65 Hz` (`Q = 0.707`) high-pass filter to protect the micro speakers
- Independent 20-band Left and Right peaking filters targeting `alsa_output.pci-0000_00_1f.3.analog-stereo`

Detailed architecture and manual setup: [English](./docs/SPEAKER-EQ-GUIDE.md) | [简体中文](./docs/SPEAKER-EQ-GUIDE.zh-CN.md) | [日本語](./docs/SPEAKER-EQ-GUIDE.ja.md)

## Repository Structure

```text
.
├── install.sh                 # Modular installer (--all / --full / interactive)
├── uninstall.sh               # Complete rollback script
├── wifi/                      # Marvell 88W8897 NetworkManager, modprobe, udev & sleep hook
├── audio/                     # ALC298 firmware patch, COEF save/restore & PipeWire 20-band EQ
├── touch/                     # iptsd tuning & raw IPTS libinput ignore rule
├── power/                     # Power button daemon, 3-tier RAPL/GPU/C-state script & hibernate
├── system/                    # zRAM, KSM, sysctl, BBR, DoT DNS, i915, NVMe & Chrome policy
├── screenshot/                # Dock launcher triggering native GNOME Screenshot via uinput
├── gnome-extensions/          # anim-speed, sysmon-desktop (CPU/W/RAM), osk-toggle, osk-no-autocap
└── docs/                      # Trilingual Benchmarks, Speaker EQ Guide & AI Agent Prompt
```

## License

MIT License. See [LICENSE](./LICENSE).

*Surface*, *Windows*, and *Dolby* are trademarks of their respective owners. This repository distributes only original scripts, configuration files, and numeric EQ curves.
