# 在 Linux（PipeWire）上复现 Surface Pro 4 Windows 杜比级扬声器音效指南

[English](./SPEAKER-EQ-GUIDE.md) | 简体中文 | [日本語](./SPEAKER-EQ-GUIDE.ja.md)

## 为什么 Surface Pro 4 在 Linux 下外放发闷、声音单薄？

Surface Pro 4 采用 **Realtek ALC298** 声卡芯片（子系统 ID：`10EC:108A`）驱动屏幕边框两侧的两个微型前置扬声器。

在 Windows 下，音频驱动会自动加载微软与杜比针对 Surface Pro 4 机身声学测量的 **Dolby Audio（DAX2）** 调音曲线——它不仅做了低频补偿（`141–328 Hz`）、削减机身腔体共振峰（`656 Hz`、`3 kHz`、`4.7 kHz`）和提升高频通透度（`9–11.25 kHz`），还针对左右声道不对称的内部腔体做了**独立左/右 20 段差异化补偿**。

而在原版 Linux 下，ALSA / PipeWire 直接向 ALC298 输出未经任何声学校正的平直信号，因此听起来声音偏小、干瘪、缺少低频和空气感。

---

## 为什么选用 PipeWire 原生 `filter-chain` 而不是 EasyEffects？

对于 **4 GB 内存**的 Surface Pro 4 来说，安装 EasyEffects 会引入 100 多个 Qt/KF6/LV2 依赖包（占近 400 MB 硬盘），且必须常驻后台进程。

而 Ubuntu 现代桌面自带的 PipeWire 内置了 **`libpipewire-module-filter-chain`** 和原生双二阶滤波器（`mixer`、`bq_highpass`、`bq_peaking`）：
- **零额外安装包**
- **零额外后台进程**
- **几乎 0 MB 额外内存占用**
- 直接在 PipeWire 音频图内原生运行，低延迟且极其稳定

---

## 完整信号链架构（`audio/10-speaker-eq.conf`）

```text
[所有应用] ──► speaker_eq_sink（默认虚拟输出，priority.session = 1500）
                 ├── 左声道 (FL)：
                 │     preamp_l（-4.5 dB 前级衰减，Gain = 0.5957）
                 │       ──► hp_l（65 Hz 低频保护高通，Q = 0.707）
                 │       ──► 左声道独立 20 段 bq_peaking EQ（47 Hz → 19688 Hz）
                 └── 右声道 (FR)：
                       preamp_r（-4.5 dB 前级衰减，Gain = 0.5957）
                         ──► hp_r（65 Hz 低频保护高通，Q = 0.707）
                         ──► 右声道独立 20 段 bq_peaking EQ（47 Hz → 19688 Hz）
                 ──► speaker_eq_output ──► alsa_output.pci-0000_00_1f.3.analog-stereo（100% 满推力）
```

### 每一级的作用
1. **前级 `-4.5 dB` 衰减（`0.5957`）**：多个频段有 `+8 dB` 至 `+10 dB` 增益，前级预留余量可防止数字削波破音。
2. **`65 Hz` 高通滤波（`bq_highpass`，`Q = 0.707`）**：微型平板扬声器物理上发不出 65 Hz 以下的超低频，切除它能有效防止大音量下振膜过载杂音。
3. **独立左/右 20 段参数 EQ**：精准补偿 Surface Pro 4 左右不对称腔体（例如 `4688 Hz`、`7125 Hz`、`9000 Hz`、`11250 Hz` 左右声道增益均独立不同）。

---

## 从零复现原理（从 Windows 声学曲线到 PipeWire）

如果你希望了解整套曲线是如何从 Windows 体系迁移到 Linux PipeWire 的：

1. **获取声学调音参数**：Windows 端的 Surface 驱动包中，针对子系统 `10EC108A` 的扬声器预设记录了各频段中心频率、带宽/Q 值与左右声道增益；
2. **映射为 PipeWire 内置滤波器节点**：
   - 每个频点对应一个 `type = builtin`、`label = bq_peaking` 节点，填入 `"Freq"`、`"Q"`、`"Gain"`；
   - 最前面串联 `mixer`（`Gain 1 = 10^(-4.5/20) ≈ 0.5957`）与 `bq_highpass`（`65.0 Hz`、`Q = 0.707`）；
3. **左右声道分别串行连线**：
   - 分别在 `links` 里连接 `preamp_l → hp_l → eq_l_*` 与 `preamp_r → hp_r → eq_r_*`；
   - `inputs = [ "preamp_l:In 1" "preamp_r:In 1" ]`，`outputs = [ "eq_l_19688:Out" "eq_r_19688:Out" ]`；
4. **绑定物理声卡输出节点**：
   - 运行以下命令查看本机物理声卡 `node.name`（Surface Pro 4 一般均为 `alsa_output.pci-0000_00_1f.3.analog-stereo`）：
     ```bash
     pw-dump | grep -A2 '"media.class": "Audio/Sink"' | grep node.name
     ```

---

## 一键部署与验证

```bash
# 1. 部署 PipeWire 原生 EQ 配置
mkdir -p ~/.config/pipewire/pipewire.conf.d
cp audio/10-speaker-eq.conf ~/.config/pipewire/pipewire.conf.d/

# 2. 关闭 GNOME 超 100% 增益（防止破音）
gsettings set org.gnome.desktop.sound allow-volume-above-100-percent false

# 3. 重启 PipeWire 生效
systemctl --user restart pipewire pipewire-pulse wireplumber
sleep 1.5

# 4. 检查默认输出与推力
wpctl status
```

在 `wpctl status` 输出中确认：
- `Filters` 下能看到 `* <ID>. speaker_eq_sink [Audio/Sink]`（带 `*` 号即为当前默认输出）；
- `Sinks` 下底层物理输出 `内置音频 模拟立体声` 音量为 `[vol: 1.00]`；
- 若未自动选中，执行一次以下命令即可持久化记住：
  ```bash
  wpctl set-volume <物理声卡ID> 1.0
  wpctl set-default <speaker_eq_sink_ID>
  ```

### 3.5mm 耳机自动旁路与统一音量条样式
安装脚本会同时部署 `audio/11-headphone-raw.conf`（基于 PipeWire 内置 `copy` 节点的逐位直通输出 `headphone_raw_sink`）以及事件驱动用户服务 `speaker-eq-autoswitch.service`（空闲 0% CPU）：
- **插入 3.5mm 耳机**：自动切换至 `headphone_raw_sink` 输出无 EQ 原声，独立记忆耳机音量，并与扬声器保持完全一致的 GNOME 音量弹窗样式；
- **拔出 3.5mm 耳机**：自动恢复 `speaker_eq_sink` 外放调音并确保底层推力 100%；
- **蓝牙 / USB / HDMI 音频**：自动跳过不干预。
