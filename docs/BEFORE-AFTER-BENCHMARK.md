# Surface Pro 4 (Ubuntu 26.04) — Before vs After Optimization Report

English | [简体中文](./BEFORE-AFTER-BENCHMARK.zh-CN.md) | [日本語](./BEFORE-AFTER-BENCHMARK.ja.md)

Test device: **Microsoft Surface Pro 4** (`Intel Core m3-6Y30` 4.5W fanless, `4 GB` soldered LPDDR3 / `3.8 GiB` usable, `128 GB` NVMe SSD, `Marvell 88W8897` Wi-Fi, `Realtek ALC298` Audio, `Ubuntu 26.04 LTS` GNOME 50 Wayland, `linux-surface` 7.3).

---

## 1. Hardware & System Metrics: Stock Ubuntu vs Tuned

| Subsystem / Metric | Stock Ubuntu Default | After Full Tuning | Real-World Impact |
| :--- | :--- | :--- | :--- |
| **Wi-Fi after Suspend (`mwifiex_pcie`)** | Firmware crashes (`Timeout cmd id = 0x10`, `FW in bad state`), dead for **~60–70 s** | Clean `pre/post` reload, reconnects in **~3–5 s** | Zero Wi-Fi lockups after lock/suspend |
| **Wi-Fi Power Save & PCIe ASPM L1.2** | `Power save: on`, `l1_2_aspm = 1`, random scan MAC on | `Power save: off`, `l1_2_aspm = 0`, `scan-rand-mac = no` | Stable latency, no random drops |
| **Built-in Microphone (`ALC298`)** | Hijacked by phantom 3.5mm jack (`0x18`) & ADC rails at `±32768` after suspend | `0x18` fixed via `alc298-surface.fw`; BIOS COEFs saved/restored on resume | Clean stereo internal mic across boots & sleep |
| **Speaker Audio Quality** | Flat, thin raw ALSA output | PipeWire native **20-band independent L/R EQ** (`-4.5 dB` preamp + `65 Hz` HPF) | Fuller bass & clear vocals, **0 MB** extra daemon |
| **CPU Preemption & I/O Boost** | `PREEMPT_LAZY`, `hwp_dynamic_boost = 0`, `governor = powersave` on AC | **`preempt = full`**, **`hwp_dynamic_boost = 1`**, AC `governor = performance` | Noticeably snappier touch, typing & app launch |
| **AC Power Limits (RAPL)** | `PL1 = 15 W` (28 s), `PL2 = 15 W` | **`PL1 = 22 W` (56 s)**, **`PL2 = 25 W`** (`PROCHOT` + `thermald` protected) | Sustained full turbo on AC without power throttling |
| **Battery Power Limits (RAPL)** | Uncapped `15 W / 15 W` spikes on battery | Balanced: **`6 W` / `15 W`** (`balance_performance`); <20%: **`4.5 W` / `8 W`** | Race-to-Idle snappiness without overheating on battery |
| **CPU Floor & Deep Idle (AC)** | `min_perf_pct = 18%`, `C8/C9/C10` enabled (up to **890 µs** wake lag) | AC: **`min_perf_pct = 60%`**, **`C8/C9/C10` disabled** (battery restores all) | Eliminates sub-millisecond UI/input wake stutter |
| **Intel HD 515 GPU (AC)** | Drops to `300 MHz` + runtime suspend (`auto`) | AC: **`850 MHz` min** (850 MHz max) + PM **`on`** (battery: `300 MHz / auto`) | Instant 60 fps scrolling & GNOME animations |
| **PCIe ASPM Policy** | `default` | AC: **`performance`** (battery: `powersave`, Marvell L1.2 kept `0`) | Zero PCIe link wake latency on AC |
| **4 GB RAM Compression (zRAM)** | Disk swap only (or `lz4` ~2.25:1) | **`zstd` zRAM 5.6 GB** (measured **~3.4:1** compression) + **KSM `smart_scan`** | Feels like 6–7 GB usable RAM for Electron/browser multitasking |
| **VFS & NVMe Caching** | `vfs_cache_pressure = 100`, `read_ahead_kb = 128` | **`vfs_cache_pressure = 50`**, **`read_ahead_kb = 256`**, `noatime` | Faster warm app restarts & smoother file access |
| **Network Stack** | TCP `cubic` + `fq_codel` + plaintext router DNS | **TCP `BBR` + `fq` + `tcp_fastopen = 3` + `tcp_slow_start_after_idle = 0` + DoT (`1.1.1.1` / `8.8.8.8`)** | Faster page loads & better Wi-Fi jitter resilience |
| **Background Services** | 49+ enabled system services (cloud-init, bolt, spice-vdagent, apport, etc.) | **37 essential services**, **0 failed units**, journal capped at `30M` | Lower idle RAM, zero unexpected daytime update spikes |
| **Overnight Standby** | `s2idle` drains **~15–30%** overnight | **`suspend-then-hibernate`** (30 min `s2idle` → 4.5 GB disk hibernate) | Near-zero overnight drain (**~0–2%**) |
| **GNOME Desktop & Touch** | Stock `1.0x` animations, tile fade redraws, no Dock screenshot button | **`0.6x` fast animations**, tile fade off, fixed Dock opacity `0.86`, 1-tap Dock Screenshot, 0.5s CPU/Watt/RAM widget | Tablet-grade responsiveness & usability |

---

## 2. Estimated Overall Performance & UX Gains

| Category | Plugged-In (AC Max) | On Battery (Balanced) | Notes |
| :--- | :---: | :---: | :--- |
| **Raw CPU / Sustained Compute** | **+15% – +25%** | **+10% – +18%** | `mitigations=off` (optional) + unlocked AC RAPL window |
| **Touch / Scrolling / UI Snappiness** | **+40% – +60%** | **+25% – +35%** | `preempt=full` + GPU 850 MHz + `C8–C10` off + `0.6x` animations |
| **App Cold / Warm Launch Speed** | **+25% – +40%** | **+15% – +25%** | `hwp_dynamic_boost=1` + AC `performance` + `vfs_cache_pressure=50` |
| **4 GB Multitasking Capacity** | **+60% – +100%** | **+60% – +100%** | `zstd` zRAM (3.4:1) + KSM + MGLRU + Chrome Memory Saver |
| **1080p Video CPU Usage (Chrome)** | **-40% – -60% CPU** | **-40% – -60% CPU** | Intel `iHD` + `i915` FBC/HuC + Wayland zero-copy VA-API |
| **Overnight Standby Battery Drain** | — | **-70% – -90% drain** | Automatic 30-min `suspend-then-hibernate` |

> Measured desktop idle temperature while plugged in at AC Max (`PL1 = 22W`, `GPU = 850 MHz`, `min_perf_pct = 60%`): **37–39°C** (`x86_pkg_temp`).
