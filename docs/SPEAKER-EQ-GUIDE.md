# Reproducing Windows-Quality Speaker Audio on Surface Pro 4 (Linux PipeWire)

English | [简体中文](./SPEAKER-EQ-GUIDE.zh-CN.md) | [日本語](./SPEAKER-EQ-GUIDE.ja.md)

## Why Do Surface Pro 4 Speakers Sound Thin on Linux?

The Microsoft Surface Pro 4 uses a **Realtek ALC298** audio codec (`SUBSYS 10EC:108A`) driving two tiny, asymmetrical front-facing stereo speakers mounted behind the display bezel.

On Windows, the audio driver pipeline applies **Dolby Audio (DAX2)** acoustic equalization specifically measured for the Surface Pro 4 enclosure — including **independent left and right channel compensation** (because the internal chassis acoustics around the left and right speakers are slightly different), mid-bass reinforcement (`141–328 Hz`), resonance taming (`656 Hz`, `3 kHz`, `4.7 kHz`), and high-frequency clarity (`9–11.25 kHz`).

On stock Linux, ALSA/PipeWire sends a completely flat signal to the ALC298 hardware, making the speakers sound noticeably hollow, quiet, and tinny.

---

## Why PipeWire Native `filter-chain` Instead of EasyEffects?

On a **4 GB RAM** Surface Pro 4, installing GUI DSP apps like EasyEffects pulls in 100+ Qt/KF6/LV2 packages (~350–400 MB disk) and keeps a background daemon running.

Instead, PipeWire already ships with **`libpipewire-module-filter-chain`** and built-in biquad filters (`mixer`, `bq_highpass`, `bq_peaking`):
- **0 extra packages**
- **0 extra background processes**
- **~0 MB extra RAM**
- Runs natively inside the PipeWire graph with minimal latency

---

## Signal Chain Architecture (`audio/10-speaker-eq.conf`)

```text
[Apps] ──► speaker_eq_sink (Virtual Default Sink, priority 1500)
              ├── Left Channel:
              │     preamp_l (-4.5 dB, Gain 0.5957)
              │       ──► hp_l (65 Hz High-Pass, Q=0.707)
              │       ──► 20-band Left bq_peaking EQ (47 Hz → 19688 Hz)
              └── Right Channel:
                    preamp_r (-4.5 dB, Gain 0.5957)
                      ──► hp_r (65 Hz High-Pass, Q=0.707)
                      ──► 20-band Right bq_peaking EQ (47 Hz → 19688 Hz)
              ──► speaker_eq_output ──► alsa_output.pci-0000_00_1f.3.analog-stereo (100% headroom)
```

### Why Each Stage Matters
1. **Preamp (`-4.5 dB` / `0.5957`)**: Several bands boost `+8 dB` to `+10 dB`. Attenuating the input first prevents digital clipping before the signal reaches the DAC.
2. **65 Hz High-Pass Filter (`bq_highpass`, `Q=0.707`)**: Sub-65 Hz frequencies cannot be reproduced by micro tablet drivers and only cause excursion distortion/rattling.
3. **Independent L/R 20-Band Peaking EQ**: Compensates for both speaker frequency response and left/right chassis asymmetry (notice e.g. `4688 Hz`, `7125 Hz`, `9000 Hz`, and `11250 Hz` differ between L and R!).

---

## How to Reproduce From Scratch (Windows Driver → PipeWire)

If you want to understand or verify how acoustic EQ presets are ported from Windows to PipeWire:

1. **Locate the acoustic preset curve** (on Windows Surface driver packs, Dolby DAX2 stores speaker graphic/parametric equalizer bands per subsystem ID such as `10EC108A` in its XML tuning profiles).
2. **Convert band centers & gains into PipeWire biquad nodes**:
   - Each frequency band becomes a `type = builtin`, `label = bq_peaking` node with `"Freq"`, `"Q"`, and `"Gain"` (dB).
   - Add a `bq_highpass` at `65 Hz` (`Q = 0.707`) for micro-speaker protection and a `mixer` preamp (`Gain 1 = 10^(-4.5/20) ≈ 0.5957`) to keep headroom clean.
3. **Chain nodes separately for `FL` and `FR`**:
   - Define `preamp_l` → `hp_l` → `eq_l_*` and `preamp_r` → `hp_r` → `eq_r_*`, linking them sequentially in `links = [ ... ]`.
   - Bind `inputs = [ "preamp_l:In 1" "preamp_r:In 1" ]` and `outputs = [ "eq_l_19688:Out" "eq_r_19688:Out" ]`.
4. **Target your physical ALSA sink**:
   - Find your sink name with:
     ```bash
     pw-dump | grep -A2 '"media.class": "Audio/Sink"' | grep node.name
     ```
   - On Surface Pro 4 (Skylake PCH), this is `alsa_output.pci-0000_00_1f.3.analog-stereo`.

---

## Quick Installation & Verification

```bash
# 1. Copy the ready-to-use PipeWire filter-chain config
mkdir -p ~/.config/pipewire/pipewire.conf.d
cp audio/10-speaker-eq.conf ~/.config/pipewire/pipewire.conf.d/

# 2. Keep GNOME over-amplification off to avoid distortion
gsettings set org.gnome.desktop.sound allow-volume-above-100-percent false

# 3. Restart PipeWire and WirePlumber
systemctl --user restart pipewire pipewire-pulse wireplumber
sleep 1.5

# 4. Verify the EQ sink is active and set as default
wpctl status
```

In `wpctl status`, verify:
- Under `Filters`, `* <ID>. speaker_eq_sink [Audio/Sink]` has the `*` default marker.
- Under `Sinks`, your underlying hardware sink (`内置音频 模拟立体声` / `Built-in Audio Analog Stereo`) is at `[vol: 1.00]` so the virtual EQ sink has full dynamic range.
- If needed, set them manually once (WirePlumber remembers them across reboots):
  ```bash
  wpctl set-volume <HW_SINK_ID> 1.0
  wpctl set-default <SPEAKER_EQ_SINK_ID>
  ```

### Automatic 3.5mm Headphone Bypass & Unified Volume OSD
The installer also deploys `audio/11-headphone-raw.conf` (`headphone_raw_sink`, a bit-exact PipeWire `copy` passthrough) together with the event-driven `speaker-eq-autoswitch.service` user unit (0% idle CPU):
- **3.5mm headphones plugged in**: automatically switches to `headphone_raw_sink` (un-EQ'd raw audio, independent headphone volume, and the same clean GNOME volume OSD style as speakers).
- **3.5mm headphones unplugged**: automatically restores `speaker_eq_sink` with 100% hardware headroom.
- **Bluetooth / USB / HDMI audio**: left untouched.
