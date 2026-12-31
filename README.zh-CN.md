# Surface Pro 4 Ubuntu 深度调优与硬件修复套件

<p align="center">
  <a href="./README.md">English</a> | <b>简体中文</b> | <a href="./README.ja.md">日本語</a>
</p>

一套经过实机长期验证、模块化、零臃肿的 **Microsoft Surface Pro 4**（Ubuntu GNOME Wayland + `linux-surface`）完整优化方案（重点针对 **4 GB 内存 + Core m3-6Y30 无风扇版** 极限压榨，同样兼容 i5 / i7 版本）。

一次性解决 Surface Pro 4 在 Linux 下的全部痛点（休眠唤醒 Wi-Fi 卡死断网、Realtek ALC298 麦克风误检与休眠爆音无声、缺少 Windows 杜比扬声器调音、合盖过夜掉电快、4 GB 内存卡顿），并提供模块化一键安装与完整回滚脚本。

---

## 相比原版默认 Ubuntu 的提升估算

| 维度 | 插电（极致满血） | 不插电（平衡模式） | 核心优化手段 |
| :--- | :---: | :---: | :--- |
| **Wi-Fi 稳定性** | 唤醒秒连不断流 | 唤醒秒连不断流 | 关闭 Marvell 88W8897 省电（`zz-` 优先级覆盖）与随机 MAC、`disable_auto_ds=1`、禁 ASPM L1.2、休眠前后安全重载 |
| **声卡与麦克风** | 麦克风稳定 + 立体声 EQ | 麦克风稳定 + 立体声 EQ | `alc298-surface.fw` 修复 `0x18` 误检、开机保存/唤醒还原 BIOS COEF 寄存器、**PipeWire 原生 20 段独立左右声道 EQ** |
| **触控与动画跟手度** | **+40% ～ +60%** | **+25% ～ +35%** | `preempt=full` 全抢占、`hwp_dynamic_boost=1`、`iptsd` 精调、插电核显 `800 MHz` 常驻、关 `C8–C10`、全局动画 `0.6x` |
| **4 GB 多任务承载** | **+60% ～ +100%** | **+60% ～ +100%** | `zstd` zRAM（实测 3.4:1 压缩）、KSM 同页合并（`smart_scan` + `MemoryKSM=yes`）、MGLRU、`vfs_cache_pressure=50`、Chrome 省内存 |
| **在线视频硬解** | **CPU 占用降 40%～60%** | **CPU 占用降 40%～60%** | Intel `iHD` 驱动 + `i915` FBC/HuC + Chrome Wayland 零拷贝 VA-API |
| **合盖过夜待机** | — | **省电 70% ～ 90%** | `suspend-then-hibernate`（前 30 分钟秒唤醒 → 超时自动转硬盘深度休眠） |

---

## 三档自动电源与硬件性能调度

由 `power/auto-power-profile.sh` 配合 `udev` + `systemd` 定时器 + 唤醒钩子实时自动切换：

| 参数项 | 插电（极致满血） | 不插电 ≥ 20%（平衡 · Race-to-Idle） | 不插电 < 20%（省电） |
| :--- | :--- | :--- | :--- |
| **系统电源模式** | `performance` | `balanced` | `power-saver` |
| **CPU 调度 / EPP** | `performance` / `performance` | `powersave` / `balance_performance` | `powersave` / `power` |
| **CPU 最低频率地板** | **60%** | 18% | 18% |
| **CPU 深休眠 `C8/C9/C10`** | **关闭（低延迟）** | 开启（深度省电） | 开启（深度省电） |
| **持续功耗墙 (`PL1`)** | **22 W（56s）** | **7 W（28s）** | **4.5 W（28s）** |
| **瞬时爆发墙 (`PL2`)** | **25 W** | **15 W** | **8 W** |
| **核显最低频率 / PM** | **800 MHz / `on`** | 300 MHz / `auto` | 300 MHz / `auto` |
| **PCIe ASPM 总线** | **`performance`** | `default` | `default` |

> 注：硬件 `PROCHOT` 过热保护与 `thermald` 温控全程运行兜底，绝不伤硬件。

---

## 在 Linux 下复现 Windows 杜比级扬声器音效

Surface Pro 4 原装前置小扬声器在 Linux 直出时声音单薄偏小，是因为缺少 Windows 端针对机身声学调校的杜比音效（DAX2）均衡曲线。

本项目内置 **零额外软件、零额外常驻进程、几乎不占内存的 PipeWire 原生 `filter-chain` 方案**（`audio/10-speaker-eq.conf`）：
- 前级 `-4.5 dB` 防削波衰减（`Gain 1 = 0.5957`）
- `65 Hz`（`Q = 0.707`）低频高通保护，防止小扬声器破音
- 独立 **左声道 20 段 + 右声道 20 段** 声学参数 EQ，直接串联至 ALC298 物理输出

📖 **完整原理与从零复现教程**：[扬声器音效复现指南（简体中文）](./docs/SPEAKER-EQ-GUIDE.zh-CN.md) | [English Guide](./docs/SPEAKER-EQ-GUIDE.md) | [日本語ガイド](./docs/SPEAKER-EQ-GUIDE.ja.md)

---

## 仓库目录结构

```text
.
├── install.sh                 # 模块化交互式 / 命令行安装脚本
├── uninstall.sh               # 一键清理回滚脚本
├── wifi/                      # Marvell 88W8897 省电关闭、ASPM L1.2 与休眠重载钩子
├── audio/                     # Realtek ALC298 误检补丁、休眠 COEF 还原 + PipeWire 20 段 EQ
├── touch/                     # iptsd 灵敏度/防误触精调与原始节点屏蔽
├── power/                     # 电源键短按锁屏/长按关机、三档功耗核显调度、休眠接力
├── system/                    # zstd zRAM、KSM、sysctl、BBR、DoT 加密 DNS、i915、Chrome 省内存
├── screenshot/                # Dock 栏一键原生系统截图按钮（uinput PrtSc）
├── gnome-extensions/          # 全局动画提速、桌面 CPU/功耗/内存监控、软键盘开关与防自动大写
└── docs/                      # 中/英/日三语扬声器音效复现指南
```

---

## 快速开始

### 前置准备
1. 安装 Ubuntu 桌面版（已在 **Ubuntu 26.04 LTS / GNOME 50 Wayland** 完整实测，兼容 Ubuntu 24.04+）。
2. 安装 [`linux-surface`](https://github.com/linux-surface/linux-surface) 专用内核、`iptsd`、`libwacom-surface` 及 `intel-media-va-driver-non-free`。
3. 如需启用休眠接力（`suspend-then-hibernate`），请先在 Surface UEFI 中关闭 Secure Boot。

### 安装

```bash
git clone https://github.com/1548san/surface-pro-4-ubuntu-tuning.git
cd surface-pro-4-ubuntu-tuning

# 交互式按需选择模块安装（推荐）
./install.sh

# 或非交互安装全部标准优化模块
./install.sh --all
```

可选进阶参数（默认不自动开启，需显式传入或在交互菜单中勾选）：
- `--enable-mitigations-off`：在 GRUB 中添加 `mitigations=off`（6 代 Skylake 释放约 10%～15% CPU 性能，会降低幽灵/熔断隔离保护）。
- `--disable-auto-updates`：关闭 APT 自动更新并无限期暂停 Snap 自动刷新（`snap refresh --hold=forever`）。
- `--setup-hibernate`：重建 4.5 GB 连续写零 `/swap.img` 并配置 `resume` 与 30 分钟 `suspend-then-hibernate`。

### 卸载与回滚

```bash
./uninstall.sh
```

---

## 免责声明与开源协议

- 已在 **Surface Pro 4（Core m3-6Y30 / 4 GB RAM / Ubuntu 26.04 LTS / `linux-surface` 7.3）** 上完整实测；脚本会自动读取核显最高频率上限，安全适配 **i5 / i7** 型号。
- *Surface*、*Windows*、*Dolby* 为各自版权方商标；本仓库仅分发原创开源脚本、系统配置与纯数值声学 EQ 参数，不包含任何闭源驱动或二进制固件。
- 采用 [MIT License](./LICENSE) 开源。
