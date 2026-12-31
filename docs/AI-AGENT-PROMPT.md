# AI Agent 1:1 Reproduction Guide

English | [简体中文](./AI-AGENT-PROMPT.zh-CN.md) | [日本語](./AI-AGENT-PROMPT.ja.md)

If you use a local AI coding or system agent (such as Antigravity, Claude Code, Codex CLI, Gemini CLI, or Cursor) on your Surface Pro 4 running Ubuntu, you can copy and paste the prompt below to reproduce the exact reference configuration automatically, with hardware-specific checks and full post-install verification.

## Copy-Paste Prompt

```text
Configure this Microsoft Surface Pro 4 running Ubuntu (GNOME Wayland) to match the exact tuning and hardware fixes in https://github.com/1548san/surface-pro-4-ubuntu-tuning.

Follow this workflow step by step:

1. Inspect local hardware first (do not hardcode mismatched device paths):
   - Check Ubuntu version, kernel (`uname -r`), CPU model, RAM size, and Secure Boot / kernel lockdown status (`/sys/kernel/security/lockdown`).
   - Check whether the `linux-surface` kernel and `iptsd` are installed. If not, install them following https://github.com/linux-surface/linux-surface/wiki/Installation-and-Setup first and tell me to reboot into the linux-surface kernel before continuing.
   - Check the actual PCI slot of the Marvell 88W8897 Wi-Fi adapter (`11ab:2b38`), the IPTS touchscreen input device name, and the PipeWire/ALSA analog stereo speaker node name (`pw-dump`).

2. Clone and apply the repository:
   - Clone `https://github.com/1548san/surface-pro-4-ubuntu-tuning.git` into a local folder.
   - Run `./install.sh --full` as the normal desktop user (NOT with `sudo ./install.sh`) to apply the complete 1:1 reference setup:
     - Wi-Fi fixes (`mwifiex_pcie` powersave off, ASPM L1.2 off, `scan-rand-mac = no`, sleep reload hook)
     - Realtek ALC298 phantom jack firmware patch, BIOS COEF save/restore hook, and PipeWire native 20-band independent L/R Speaker EQ (`10-speaker-eq.conf`)
     - Touchscreen `iptsd` tuning and raw IPTS libinput ignore rule
     - Custom power button (short press = lock, >=1s press = GNOME shutdown dialog) and 3-tier automatic AC/Battery power profile (RAPL PL1/PL2, CPU governor/EPP/min_perf_pct/C8-C10, Intel GPU min freq/PM, PCIe ASPM, HWP dynamic boost)
     - Low-RAM stack (`zstd` zRAM, low-RAM sysctl VM tuning, KSM `smart_scan` + `MemoryKSM=yes`), TCP BBR + DoT DNS, `i915` FBC/HuC, NVMe `read_ahead_kb=256`, `preempt=full`, Chrome Wayland touch/VA-API + Memory Saver
     - GNOME extensions (0.6x animation speed, 0.5s CPU/Watt/RAM desktop widget, OSK toggle, OSK no-autocap), HiDPI scaling, and Dock native Screenshot launcher
     - Unused system & user background service trimming and 30M journal cap
     - Optional reference extras included in `--full`: 4.5 GB `/swap.img` + 30-min `suspend-then-hibernate` (only if Secure Boot is off), `mitigations=off`, and disabling background auto-updates. (If I prefer to keep Secure Boot, CPU mitigations, or auto-updates enabled, ask me before applying those three flags or use `./install.sh --all` instead.)

3. Check device-specific details that may vary by unit:
   - If the hardware ALSA speaker sink name differs from `alsa_output.pci-0000_00_1f.3.analog-stereo`, update `target.object` in `~/.config/pipewire/pipewire.conf.d/10-speaker-eq.conf`, restart PipeWire, and set `speaker_eq_sink` as default sink with physical sink volume at 100%.
   - Ensure the default PipeWire audio source is set to the internal microphone (`analog-input-internal-mic`).
   - Check `/etc/fstab` for the root partition and add `noatime` if not already present (safely without breaking mount options), and verify `fstrim.timer` is enabled.
   - Never attempt MSR 0x150 undervolting (locked by Surface Plundervolt microcode).

4. Verify every subsystem and print a concise pass/fail checklist:
   - `systemctl --failed` shows 0 failed units
   - `iw dev <wifi> get power_save` is `off` and PCIe `l1_2_aspm` is `0`
   - `wpctl status` shows `Surface Pro 4 Speaker EQ` as default sink (`*`) and internal mic active
   - `zramctl` shows `zstd` active and `/sys/kernel/mm/ksm/run` is `1`
   - `sysctl net.ipv4.tcp_congestion_control` is `bbr`
   - Current AC/Battery power profile matches `/usr/local/sbin/auto-power-profile.sh`
   - All 4 GNOME extensions are listed in `enabled-extensions`
   - If hibernation was configured, confirm `resume=` and `resume_offset=` in `/etc/default/grub.d/99-hibernate.cfg` match `findmnt -no UUID /` and `filefrag -v /swap.img`.

5. Tell me to reboot once so all kernel parameters, audio firmware patches, initramfs/dracut resume settings, and GNOME Shell extensions take full effect.
```

## Notes

- To install only the standard modules (keeping CPU mitigations, auto-updates, and current swap untouched), replace `--full` in the prompt with `--all`.
- To revert everything back to stock Ubuntu defaults, run `./uninstall.sh` and reboot.
