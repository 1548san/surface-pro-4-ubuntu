# Surface Pro 4 Ubuntu Performance & Tablet Experience

English | [简体中文](./README.zh-CN.md) | [日本語](./README.ja.md)

Performance tuning, touch usability improvements, and hardware fixes for **Microsoft Surface Pro 4** running **Ubuntu (GNOME Wayland + `linux-surface`)** — addressing sleep Wi-Fi hangs, built-in microphone failure, flat speaker output, high overnight standby drain, and 4 GB RAM pressure.

Developed and verified on a **Surface Pro 4 (Core m3-6Y30 / 4 GB RAM / Ubuntu 26.04 LTS)**, compatible with **Ubuntu 24.04 LTS** and **i5 / i7** models. The low-RAM, scheduling, networking, and GNOME tablet-UX modules also work on **similarly configured 4 GB Ubuntu touch tablets**.

## Improvements

Measured on a 4 GB Core m3-6Y30 Surface Pro 4 compared against a stock Ubuntu installation:

| Area | Measured / Estimated Gain | Summary |
| :--- | :--- | :--- |
| **Touch & UI responsiveness** | **+40% to +60%** | Faster scrolling, window transitions, and touch response; eliminates micro-stutter on AC |
| **App launch speed** | **+25% to +40%** | Shorter cold and warm startup latency for frequently used applications |
| **4 GB RAM multitasking** | **+60% to +100%** | Higher-ratio zRAM compression, KSM page deduplication, and reduced background daemons |
| **Sustained AC performance** | **+15% to +25%** | Raises AC power limits with performance scheduling; switches back to cool/balanced profiles on battery |
| **1080p video decoding** | **-40% to -60% CPU load** | Enables Intel VA-API hardware decode for cooler, smoother playback and lower power draw |
| **Overnight standby drain** | **-70% to -90% drain** | Transitions to disk hibernation after 30 min closed, reducing overnight drain from ~15–30% to ~0–2% |
| **Wi-Fi after sleep** | **60–70 s hang -> 3–5 s** | Disables Wi-Fi power saving and ASPM L1.2 with clean driver reload across sleep |
| **Mic & speaker audio** | **Mic fixed / fuller speakers** | Fixes built-in mic detection and resume noise; applies a PipeWire native 20-band stereo EQ |
| **Tablet desktop tools** | **Native integration** | Power button short=lock / long=shutdown menu, top-bar OSK toggle, Dock screenshot, CPU/W/RAM widget |

Full parameter and telemetry report: [English](./docs/BEFORE-AFTER-BENCHMARK.md) | [简体中文](./docs/BEFORE-AFTER-BENCHMARK.zh-CN.md) | [日本語](./docs/BEFORE-AFTER-BENCHMARK.ja.md)

## Installation

### Prerequisites

- Ubuntu 24.04 LTS or Ubuntu 26.04 LTS (GNOME Wayland)
- Surface Pro 4: [`linux-surface`](https://github.com/linux-surface/linux-surface/wiki/Installation-and-Setup) kernel and `iptsd` installed (not required for other tablet brands)
- Secure Boot disabled in UEFI if enabling disk hibernation

### Option A: Terminal Install

Run as your **normal desktop user** (do not prefix `./install.sh` with `sudo`; the script prompts for privileges where required):

```bash
sudo apt update && sudo apt install -y git
git clone https://github.com/1548san/surface-pro-4-ubuntu.git
cd surface-pro-4-ubuntu
./install.sh
```

Interactive mode prompts for each of the 8 modules (`Enter` to install, `n` to skip). Non-interactive presets:

- `./install.sh --all`: Installs all standard modules (1–7) without modifying swap, CPU mitigations, or automatic updates
- `./install.sh --full`: Applies the complete reference setup (adds 30-min disk hibernation, `mitigations=off`, and disabled background updates)

Reboot once after installation:

```bash
sudo reboot
```

Missing packages, PipeWire default EQ routing, Dock screenshot sudoers, and GNOME 46–50 extensions are configured automatically.

### Option B: Automated Setup with an AI Agent

If you use a local AI agent (Antigravity, Claude Code, Codex CLI, Gemini CLI, or Cursor), copy the prompt from the guide below to run hardware detection, module installation, and verification automatically:

[AI Agent Setup Guide (English)](./docs/AI-AGENT-PROMPT.md) | [简体中文](./docs/AI-AGENT-PROMPT.zh-CN.md) | [日本語](./docs/AI-AGENT-PROMPT.ja.md)

### Verification

After rebooting, verify core components:

```bash
zramctl                                           # Confirms zstd zRAM is active
wpctl status | grep speaker_eq_sink               # * indicates Speaker EQ is the default sink
iw dev $(nmcli -t -f DEVICE,TYPE dev | awk -F: '$2=="wifi"{print $1;exit}') get power_save
```

### Uninstall

Run the rollback script and reboot to restore stock Ubuntu defaults:

```bash
./uninstall.sh
sudo reboot
```

## Compatibility with Other 4 GB Tablets

The low-RAM, scheduling, networking, and GNOME tablet-UX modules are hardware-independent and work on other 4 GB RAM Ubuntu touch tablets and 2-in-1s (Surface Go, Surface Pro 3/5/6/7, Lenovo Miix, ThinkPad X1 Tablet, Dell Latitude 2-in-1, etc.).

Run `./install.sh` interactively on non-Surface Pro 4 devices and select modules as follows:

| Module | Scope | Other 4 GB Tablets | Summary |
| :--- | :--- | :--- | :--- |
| **5/8 System, Low-RAM & Net** | Universal | **Recommended (`Y`)** | `zstd` zRAM, KSM deduplication, low-RAM `sysctl`, `preempt=full`, TCP BBR, DoT DNS, Chrome Memory Saver & VA-API |
| **6/8 GNOME Desktop & Tablet UX** | Universal | **Recommended (`Y`)** | Fast animations, desktop monitor widget, top-bar OSK toggle, no auto-caps, HiDPI scaling, Dock screenshot button |
| **7/8 Background Service Trim** | Universal | **Recommended (`Y`)** | Disables unused cloud, VM, and indexing daemons and caps journal size |
| **8/8 `suspend-then-hibernate`** | Universal (4 GB) | **Optional (`Y`)** | Requires Secure Boot disabled; adjust `/swap.img` size if RAM exceeds 4 GB |
| **4/8 Power Button & Auto Power** | Intel platforms | **Optional (check TDP)** | Power button daemon supports generic `Power Button`; 3-tier power script targets Intel CPUs/iGPUs — review `PL1`/`PL2` for your TDP |
| **1/8 Wi-Fi (`mwifiex_pcie`)** | Marvell 88W8897 | **Skip (`n`)** | Only for Marvell `11ab:2b38` adapters (Surface Pro 4/5/6, Book 1/2); skip for Intel/Realtek/Qualcomm Wi-Fi |
| **2/8 Audio (`ALC298` + EQ)** | Surface Pro 4 only | **Skip (`n`)** | Pin patch, HDA COEF restore, and speaker EQ curve are specific to Surface Pro 4 hardware |
| **3/8 Touchscreen (`iptsd`)** | Surface IPTS only | **Skip (`n`)** | Only for Surface devices using `iptsd`; standard HID/I2C touchscreens do not require this module |

## Technical Details

### Optional Flags

- `--setup-hibernate`: Creates a 4.5 GB zero-filled `/swap.img` and configures 30-minute `suspend-then-hibernate` (`dracut` or `initramfs-tools`)
- `--enable-mitigations-off`: Appends `mitigations=off` to GRUB (reduces Skylake mitigation overhead; lowers side-channel isolation)
- `--disable-auto-updates`: Disables APT periodic upgrades and holds Snap refreshes (`snap refresh --hold=forever`)

### 3-Tier Automatic Power and Thermal Profiles

`power/auto-power-profile.sh` is triggered by `udev` (AC events), a 60-second `systemd` timer, and `systemd-sleep` on resume:

| Parameter | AC Power | Battery (>= 20%) | Battery (< 20%) |
| :--- | :--- | :--- | :--- |
| `powerprofilesctl` | `performance` | `balanced` | `power-saver` |
| CPU governor / EPP | `performance` / `performance` | `powersave` / `balance_performance` | `powersave` / `balance_power` |
| `intel_pstate/min_perf_pct` | `60` | `18` | `18` |
| `C8 / C9 / C10` idle states | Disabled | Enabled | Enabled |
| RAPL `PL1` (window) | `22 W` (`56 s`) | `6 W` (`28 s`) | `4.5 W` (`28 s`) |
| RAPL `PL2` | `25 W` | `15 W` | `8 W` |
| Intel GPU `gt_min_freq_mhz` / PM | `850 MHz` / `on` | `300 MHz` / `auto` | `300 MHz` / `auto` |
| PCIe ASPM policy | `performance` | `powersave` | `powersave` |

Hardware `PROCHOT` and `thermald` remain active at all times. Under light desktop load on AC, measured `x86_pkg_temp` on Core m3-6Y30 is 37–39°C.

### Speaker Acoustic Equalization (PipeWire Native)

`audio/10-speaker-eq.conf` uses PipeWire's built-in `libpipewire-module-filter-chain` with no extra daemon dependencies:

- `-4.5 dB` preamp (`0.5957`) to prevent digital clipping
- `65 Hz` (`Q = 0.707`) high-pass filter to protect the micro speakers
- Independent 20-band Left and Right peaking filters targeting `alsa_output.pci-0000_00_1f.3.analog-stereo`
- Automatic 3.5mm headphone bypass (`audio/11-headphone-raw.conf` + `speaker-eq-autoswitch.service`): switches to bit-exact un-EQ'd passthrough when headphones are plugged in and back to Speaker EQ when unplugged, keeping independent volumes and a unified GNOME volume OSD

Architecture and manual setup: [English](./docs/SPEAKER-EQ-GUIDE.md) | [简体中文](./docs/SPEAKER-EQ-GUIDE.zh-CN.md) | [日本語](./docs/SPEAKER-EQ-GUIDE.ja.md)

### Repository Structure

```text
.
├── install.sh                 # Modular installer (interactive / --all / --full)
├── uninstall.sh               # Rollback script
├── wifi/                      # Marvell 88W8897 NetworkManager, modprobe, udev & sleep hook
├── audio/                     # ALC298 firmware patch, COEF save/restore & PipeWire 20-band EQ
├── touch/                     # iptsd tuning & raw IPTS libinput ignore rule
├── power/                     # Power button daemon, 3-tier RAPL/GPU/C-state script & hibernate
├── system/                    # zRAM, KSM, sysctl, BBR, DoT DNS, i915, NVMe & Chrome policy
├── screenshot/                # Dock launcher triggering native GNOME Screenshot via uinput
├── gnome-extensions/          # anim-speed, sysmon-desktop (CPU/W/RAM), osk-toggle, osk-no-autocap
└── docs/                      # Trilingual Benchmarks, Speaker EQ Guide & AI Agent Guide
```

## License

MIT License. See [LICENSE](./LICENSE).

*Surface*, *Windows*, and *Dolby* are trademarks of their respective owners. This repository distributes only original scripts, configuration files, and numeric EQ curves.
