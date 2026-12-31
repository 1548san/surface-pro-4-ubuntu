<div align="center">

# Surface Pro 4 Ubuntu 深度调优与硬件修复套件

**让 4 GB 内存的老款 Surface Pro 4 在 Ubuntu 上告别卡顿、断网和爆音，变身丝滑主力平板。**

[![硬件](https://img.shields.io/badge/适用机型-Surface%20Pro%204%20(m3%20%2F%20i5%20%2F%20i7)-0078D4?style=flat-square)](https://github.com/linux-surface/linux-surface)
[![系统](https://img.shields.io/badge/系统-Ubuntu%2024.04%20%2F%2026.04%20GNOME%20Wayland-E95420?style=flat-square)](https://ubuntu.com/)
[![音效](https://img.shields.io/badge/音效-PipeWire%20原生%2020%20段%20EQ-2ea44f?style=flat-square)](./docs/SPEAKER-EQ-GUIDE.zh-CN.md)
[![协议](https://img.shields.io/badge/License-MIT-blue?style=flat-square)](./LICENSE)

[English](./README.md) · **简体中文** · [日本語](./README.ja.md)

</div>

---

## 一眼看懂：它是干什么的？能提升多少？

> [!TIP]
> **零臃肿软件、零额外后台驻留。** 全部基于 Linux 内核原生 `sysfs`、`systemd`、`udev` 与 `PipeWire` 实现，专为 4 GB 小内存 Surface Pro 4 打造。

- **日常流畅度与跟手度 +45% ～ +70%** — `preempt=full` 全抢占、`hwp_dynamic_boost=1`、插电核显 `800 MHz` 常驻 + 关 `C8–C10`、`0.6x` 极速动画
- **4 GB 内存多任务承载 +60% ～ +100%** — `zstd` zRAM（实测 **3.4:1** 压缩）+ 内核 KSM 同页合并 + MGLRU + Chrome 省内存
- **Wi-Fi 与内置麦克风顽疾彻底根治** — 休眠唤醒 Wi-Fi **3 秒秒连**（原版卡死 60～70 秒）；解决 ALC298 假插孔抢占与休眠爆音无声
- **零内存复刻 Windows 杜比级外放音效** — PipeWire 原生 **左右独立 20 段 EQ**（`-4.5 dB` 前级 + `65 Hz` 低频保护）
- **合盖过夜待机省电 70% ～ 90%** — 30 分钟自动 `suspend-then-hibernate`（短时秒唤醒 → 超时自动硬盘休眠几乎 0 掉电）

---

## 优化前后核心对比一览

| 维度 | 原版默认 Ubuntu | 使用本套件优化后 | 实际效果提升 |
| :--- | :--- | :--- | :---: |
| **休眠唤醒 Wi-Fi** | 固件崩溃超时（失灵 **60～70 秒**） | 休眠安全重载、关省电与 ASPM L1.2 | **~3 秒自动重连** |
| **内置麦克风（ALC298）** | 假插孔误检 / 休眠后 `±32768` 爆音 | `alc298-surface.fw` + BIOS COEF 自动还原 | **重启/休眠 100% 稳定** |
| **扬声器音质** | ALSA 原始平直输出、发闷小声 | PipeWire 原生 20 段独立 L/R EQ（0 额外软件） | **饱满清晰接近 Windows** |
| **触控 / 滚动 / 动画** | `PREEMPT_LAZY`、核显 `300 MHz`、`1.0x` | `preempt=full`、插电 `800 MHz`、关 `C8–C10`、`0.6x` | **跟手度 +40%～+60%** |
| **软件启动速度** | `hwp_dynamic_boost=0`、`vfs=100` | `hwp_dynamic_boost=1`、插电 `performance`、`vfs=50` | **提速 +25%～+40%** |
| **4 GB 多任务承载** | 硬盘 swap / `lz4`、49+ 后台服务 | `zstd` zRAM（3.4:1）+ KSM + 精简至 37 项 | **承载 +60%～+100%** |
| **1080p 在线视频** | 高 CPU 软解、机身易发热 | Intel `iHD` + `i915` FBC/HuC + 零拷贝 VA-API | **CPU 占用降 40%～60%** |
| **合盖过夜待机** | `s2idle` 一晚掉电 15%～30% | 30 分钟自动转硬盘休眠 | **省电 70%～90%** |

📊 **查看完整 16 项硬件参数与实测对比报表**：[简体中文报表](./docs/BEFORE-AFTER-BENCHMARK.zh-CN.md) · [English Report](./docs/BEFORE-AFTER-BENCHMARK.md) · [日本語レポート](./docs/BEFORE-AFTER-BENCHMARK.ja.md)

---

## 三档自动电源与硬件性能调度

插拔充电器或电量变化时自动实时切换（`power/auto-power-profile.sh`）：

| 参数项 | 插电（极致满血） | 不插电 ≥ 20%（平衡 · Race-to-Idle） | 不插电 < 20%（省电） |
| :--- | :--- | :--- | :--- |
| **系统电源模式** | `performance` | `balanced` | `power-saver` |
| **CPU 调度 / EPP** | `performance` / `performance` | `powersave` / `balance_performance` | `powersave` / `power` |
| **CPU 最低频率地板** | **60%** | 18% | 18% |
| **深休眠 `C8/C9/C10`** | **关闭（低延迟）** | 开启（深度省电） | 开启（深度省电） |
| **持续功耗墙 (`PL1`)** | **22 W（56s）** | **7 W（28s）** | **4.5 W（28s）** |
| **瞬时爆发墙 (`PL2`)** | **25 W** | **15 W** | **8 W** |
| **核显最低频率 / PM** | **800 MHz / `on`** | 300 MHz / `auto` | 300 MHz / `auto` |
| **PCIe ASPM 总线** | **`performance`** | `default` | `default` |

> [!NOTE]
> 芯片硬件 `PROCHOT` 过热保护与 `thermald` 全程开启兜底；无风扇 Core m3-6Y30 插电极致模式下轻载桌面实测温度仅 **37～39°C**。

---

## 零内存复现 Windows 杜比级扬声器音效

不用装近 400 MB 的 EasyEffects，直接利用 PipeWire 原生 `libpipewire-module-filter-chain`（`audio/10-speaker-eq.conf`），串联 **-4.5 dB 前级防削波 → 65 Hz 低频保护高通 → 左右独立 20 段参数 EQ**，零额外进程、零额外内存。

📖 **查看完整原理与从零复现步骤**：[扬声器音效复现指南（简体中文）](./docs/SPEAKER-EQ-GUIDE.zh-CN.md) · [English Guide](./docs/SPEAKER-EQ-GUIDE.md) · [日本語ガイド](./docs/SPEAKER-EQ-GUIDE.ja.md)

---

## 快速安装

### 前置条件
1. Ubuntu 桌面版（已在 **Ubuntu 26.04 LTS / GNOME 50 Wayland** 完整实测，兼容 Ubuntu 24.04+）。
2. 已安装 [`linux-surface`](https://github.com/linux-surface/linux-surface) 内核、`iptsd`、`libwacom-surface`、`intel-media-va-driver-non-free`。
3. 如需启用休眠接力，请先在 Surface UEFI 关闭 Secure Boot。

### 一键部署

```bash
git clone https://github.com/1548san/surface-pro-4-ubuntu-tuning.git
cd surface-pro-4-ubuntu-tuning

# 交互式按需勾选模块安装（推荐）
./install.sh

# 或直接安装全部标准模块
./install.sh --all
```

可选进阶开关（默认关闭，需显式启用）：
- `--setup-hibernate` — 重建 4.5 GB 连续写零 `/swap.img` 并开启 30 分钟 `suspend-then-hibernate`
- `--enable-mitigations-off` — GRUB 开启 `mitigations=off`（6 代 Skylake 释放约 10%～15% CPU）
- `--disable-auto-updates` — 停止 APT 自动更新并无限期暂停 Snap 自动刷新

### 一键卸载回滚

```bash
./uninstall.sh
```

---

## 目录结构

```text
.
├── install.sh / uninstall.sh   # 模块化一键安装与完整回滚脚本
├── wifi/                       # Marvell 88W8897 省电关闭、ASPM L1.2 与休眠重载钩子
├── audio/                      # Realtek ALC298 误检/COEF 还原 + PipeWire 20 段 L/R EQ
├── touch/                      # iptsd 精调与原始触摸节点屏蔽
├── power/                      # 电源键短按锁屏/长按关机、三档功耗核显调度、休眠接力
├── system/                     # zstd zRAM、KSM、sysctl、BBR、DoT DNS、i915、Chrome 省内存
├── screenshot/                 # Dock 一键原生系统截图按钮（uinput PrtSc）
├── gnome-extensions/           # 全局动画提速(0.6x)、桌面 CPU/功耗/内存监控、软键盘增强
└── docs/                       # 中/英/日三语优化对比报表与扬声器 EQ 复现指南
```

---

## 免责声明与协议

- 已在 **Surface Pro 4（Core m3-6Y30 / 4 GB / Ubuntu 26.04 LTS / `linux-surface` 7.3）** 上完整实测，核显频率上限自动适配 **i5 / i7** 型号。
- *Surface*、*Windows*、*Dolby* 为各自权利人商标；本仓库仅包含原创开源脚本、配置文件与纯数值声学 EQ 曲线。
- 基于 [MIT License](./LICENSE) 开源。
