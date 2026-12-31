# surface-pro-4-ubuntu-tuning

[English](./README.md) | 简体中文 | [日本語](./README.ja.md)

面向 **Microsoft Surface Pro 4（Ubuntu GNOME Wayland + `linux-surface`）** 的一站式硬件修复、扬声器声学调音、自动功耗调度与低内存优化方案。

本仓库在 **Surface Pro 4（Core m3-6Y30、4 GB 内存、128 GB NVMe、Ubuntu 26.04 LTS、GNOME 50 Wayland、`linux-surface` 7.3）** 上完成开发与实测；兼容 **Ubuntu 24.04 LTS（GNOME 46）** 及 **i5 / i7** 型号，同时其中低内存、GNOME 触控交互、网络与后台精简模块也可直接用于**大多数 4 GB 内存的 Ubuntu 触控平板 / 二合一设备**（详见[其他 4 GB 触控平板通用说明](#其他-4-gb-触控平板通用说明)）。

## 能解决什么问题、提升多少效果

以下为 4 GB 内存 Core m3-6Y30 机型对比原版 Ubuntu 的实测与综合提升：

| 维度 | 实测 / 综合提升 | 日常体验变化 |
| :--- | :--- | :--- |
| **触控、滚动与界面流畅度** | **+40% ～ +60%** | `preempt=full`、插电核显 `800 MHz` 保底、关 C8–C10 唤醒延迟、`0.6x` 轻快动画 |
| **应用冷 / 热启动速度** | **+25% ～ +40%** | `hwp_dynamic_boost=1`、插电 `performance` 调度、`vfs_cache_pressure=50`、NVMe 优化 |
| **4 GB 内存多任务承载** | **+60% ～ +100%** | `zstd` zRAM（实测 ~3.4:1 压缩比）、KSM 同页合并、Chrome 内存节省、精简后台服务 |
| **插电 CPU 持续算力** | **+15% ～ +25%** | 插电功耗墙调至 `22 W` / `25 W`（`56 s` 窗口），可选 `mitigations=off` |
| **1080p 在线视频 CPU 占用** | **降低 40% ～ 60%** | Intel `iHD` 硬件解码、`i915` FBC/HuC、Chrome Wayland 零拷贝硬解 |
| **合盖过夜待机耗电** | **省电 70% ～ 90%** | 从 `s2idle` 一晚掉电 15%–30% 降至 ~0–2%（30 分钟自动转硬盘休眠） |
| **休眠唤醒 Wi-Fi** | **卡死 60–70 秒 → 3–5 秒** | 关闭 `mwifiex` 省电与 ASPM L1.2，休眠前后安全重载网卡 |
| **麦克风与扬声器** | **失效/单薄 → 接近 Windows** | 修复 ALC298 假插孔与唤醒爆音，PipeWire 原生 20 段分声道扬声器 EQ |

完整逐项参数与实测报表：[简体中文](./docs/BEFORE-AFTER-BENCHMARK.zh-CN.md) | [English](./docs/BEFORE-AFTER-BENCHMARK.md) | [日本語](./docs/BEFORE-AFTER-BENCHMARK.ja.md)

## 快速安装

### 准备工作

- Ubuntu 24.04 LTS 或 Ubuntu 26.04 LTS（GNOME Wayland 桌面）
- 已按官方说明安装 [`linux-surface`](https://github.com/linux-surface/linux-surface/wiki/Installation-and-Setup) 内核与 `iptsd` 触控驱动
- 如需启用硬盘休眠，须先在 Surface UEFI 中关闭 Secure Boot

### 方式一：终端直接安装（普通用户推荐）

打开终端，直接以**当前普通用户**执行以下命令（切勿使用 `sudo ./install.sh`，脚本在需要权限时会自动提示输入密码）：

```bash
sudo apt update && sudo apt install -y git
git clone https://github.com/1548san/surface-pro-4-ubuntu-tuning.git
cd surface-pro-4-ubuntu-tuning

# 交互式逐项选择模块（回车安装，输入 n 跳过）
./install.sh

# 或一键应用与参考机 100% 一致的完整配置
./install.sh --full
```

安装完成后重启一次：

```bash
sudo reboot
```

常用参数说明：

- `./install.sh --all`：非交互安装全部标准模块（1–7），不改动 swap、CPU 漏洞缓解与系统自动更新。
- `./install.sh --full`：**100% 复刻参考机完整状态**（等同 `--all --setup-hibernate --enable-mitigations-off --disable-auto-updates`）。
- 也可按需单独追加：
  - `--setup-hibernate`：创建 4.5 GB 连续写零的 `/swap.img` 并配置 30 分钟 `suspend-then-hibernate`（自动适配 `dracut` / `initramfs-tools`）。
  - `--enable-mitigations-off`：在 GRUB 中添加 `mitigations=off`（降低 6 代 Skylake 漏洞缓解开销，同时降低侧信道隔离保护）。
  - `--disable-auto-updates`：关闭 APT 自动更新并暂停 Snap 后台刷新（`snap refresh --hold=forever`）。

脚本会自动安装缺失依赖（`systemd-zram-generator`、`intel-media-va-driver-non-free`），并自动切换 PipeWire 默认 EQ 输出、配置 Dock 截图按钮免密规则及 GNOME 46–50 扩展。

### 方式二：用 AI Agent 自动 100% 复刻

如果你在本机装有 AI Agent（如 Antigravity、Claude Code、Codex CLI、Gemini CLI 或 Cursor），可以直接复制我们准备好的复刻提示词发给它。它会自动检测你的机器硬件差异（如触控版本、声卡节点、`/etc/fstab` 的 `noatime`）、完成全套部署，并逐项跑完验证清单确保 100% 生效。

点击获取可直接复制的提示词：
[AI Agent 一键复刻指南（简体中文）](./docs/AI-AGENT-PROMPT.zh-CN.md) | [English](./docs/AI-AGENT-PROMPT.md) | [日本語](./docs/AI-AGENT-PROMPT.ja.md)

### 重启后快速检查

```bash
zramctl                                           # 确认 zstd zRAM 已启用
wpctl status | grep -A 5 "Sinks:"                 # 确认 Surface Pro 4 Speaker EQ 带 * 号为默认输出
iw dev $(nmcli -t -f DEVICE,TYPE dev | awk -F: '$2=="wifi"{print $1;exit}') get power_save
```

### 卸载与回滚

如需完全恢复至原版 Ubuntu 默认设置：

```bash
./uninstall.sh
sudo reboot
```

## 其他 4 GB 触控平板通用说明

本仓库的**低内存优化、桌面流畅度、触控交互工具与后台精简**并不局限于 Surface Pro 4。如果你使用的是其他 4 GB 内存的 Ubuntu（GNOME Wayland）触控平板或二合一设备（如 Surface Go、Surface Pro 3/5/6/7、联想 Miix / ThinkPad X1 Tablet、Dell Latitude 二合一、驰为等），可直接运行交互式 `./install.sh`，按下面表格选择通用模块安装、跳过 Surface Pro 4 专用硬件模块即可：

| 模块 | 适用范围 | 其他 4 GB 平板建议 | 说明 |
| :--- | :--- | :--- | :--- |
| **5/8 系统、低内存与网络** | 通用 | **推荐安装（`Y`）** | `zstd` zRAM、KSM 同页合并、低内存 `sysctl`、`preempt=full`、TCP BBR、DoT DNS、NVMe 预读、Chrome Wayland 与省内存策略。（`i915-surface.conf` 仅对 Intel 核显生效，非 Intel 平台无副作用。） |
| **6/8 GNOME 触控体验与扩展** | 通用 | **推荐安装（`Y`）** | `0.6x` 轻快动画、桌面 CPU/功耗/内存卡片、顶栏软键盘一键开关、禁首字母自动大写、高分屏缩放、Dock 原生一键截图按钮。 |
| **7/8 精简无用后台服务** | 通用 | **推荐安装（`Y`）** | 关闭云主机/虚拟机/后台索引等冗余服务并将日志限制在 30M，适用于所有 Ubuntu 桌面设备。 |
| **8/8 休眠接力（可选）** | 通用（4 GB 内存） | **按需安装（`Y`）** | 适用于所有已关闭 Secure Boot 的 4 GB 内存设备；如内存大于 4 GB，需相应增大 `/swap.img` 容量。 |
| **4/8 电源键与三档自动调度** | Intel 平台半通用 | **按需（需核对功耗）** | `auto-power-profile.sh` 依赖 Intel `intel_pstate` / `intel-rapl:0` / Intel 核显，不同 CPU 建议按实际 TDP 调整 `PL1`/`PL2` 瓦数；电源键脚本会自动回退匹配通用 `Power Button`。 |
| **1/8 Wi-Fi（`mwifiex_pcie`）** | 仅 Marvell 88W8897 | **跳过（`n`）** | 仅适用于搭载 Marvell `11ab:2b38` 网卡的机型（如 Surface Pro 4/5/6、Surface Book 1/2）；Intel / Realtek / 高通网卡请勿安装。 |
| **2/8 声卡（`ALC298` + EQ）** | 仅 Surface Pro 4 | **跳过（`n`）** | 引脚补丁（`10EC:108A`）、COEF 还原脚本与扬声器 EQ 曲线均为 Surface Pro 4 机身专用，其他型号请勿安装。 |
| **3/8 触摸屏（`iptsd`）** | 仅 Surface IPTS | **跳过（`n`）** | 仅适用于使用 `iptsd` 的 Surface 机型；标准 I2C/HID 触摸屏平板请直接跳过。 |

## 三档自动电源与硬件调度

`power/auto-power-profile.sh` 通过 `udev`（插拔电源事件）、60 秒 `systemd` 定时器与 `systemd-sleep` 唤醒钩子自动切换：

| 参数 | 插电 | 电池（>= 20%） | 电池（< 20%） |
| :--- | :--- | :--- | :--- |
| `powerprofilesctl` | `performance` | `balanced` | `power-saver` |
| CPU 调度 / EPP | `performance` / `performance` | `powersave` / `balance_performance` | `powersave` / `power` |
| `intel_pstate/min_perf_pct` | `60` | `18` | `18` |
| `C8 / C9 / C10` 深度休眠 | 禁用 | 启用 | 启用 |
| RAPL `PL1`（时间窗） | `22 W`（`56 s`） | `7 W`（`28 s`） | `4.5 W`（`28 s`） |
| RAPL `PL2` | `25 W` | `15 W` | `8 W` |
| Intel 核显 `gt_min_freq_mhz` / PM | `800 MHz` / `on` | `300 MHz` / `auto` | `300 MHz` / `auto` |
| PCIe ASPM 策略 | `performance` | `default` | `default` |

硬件 `PROCHOT` 过热保护与 `thermald` 始终保持启用。Core m3-6Y30 插电轻负载桌面下实测 `x86_pkg_temp` 约为 37–39°C。

## 扬声器声学均衡（PipeWire 原生方案）

为避免引入 EasyEffects 等额外常驻软件，`audio/10-speaker-eq.conf` 直接使用 PipeWire 内置的 `libpipewire-module-filter-chain`：

- 前级 `-4.5 dB` 衰减（`0.5957`），防止多频段增益削波失真
- `65 Hz`（`Q = 0.707`）高通滤波，保护微型扬声器振膜
- 左右声道独立 20 段参数 EQ，输出至 `alsa_output.pci-0000_00_1f.3.analog-stereo`

详细信号链说明与手动部署步骤：[简体中文](./docs/SPEAKER-EQ-GUIDE.zh-CN.md) | [English](./docs/SPEAKER-EQ-GUIDE.md) | [日本語](./docs/SPEAKER-EQ-GUIDE.ja.md)

## 目录结构

```text
.
├── install.sh                 # 模块化安装脚本（交互 / --all / --full）
├── uninstall.sh               # 完整回滚卸载脚本
├── wifi/                      # Marvell 88W8897 NetworkManager、modprobe、udev 与休眠钩子
├── audio/                     # ALC298 固件补丁、COEF 保存还原脚本与 PipeWire 20 段 EQ
├── touch/                     # iptsd 调优与原始 IPTS 节点屏蔽规则
├── power/                     # 电源键守护脚本、三档 RAPL/GPU/C-state 调度与休眠配置
├── system/                    # zRAM、KSM、sysctl、BBR、DoT DNS、i915、NVMe 与 Chrome 策略
├── screenshot/                # 基于 uinput 的 Dock 原生系统截图启动器
├── gnome-extensions/          # anim-speed、sysmon-desktop（CPU/功耗/内存）、osk-toggle、osk-no-autocap
└── docs/                      # 三语对比报表、扬声器 EQ 指南与 AI Agent 1:1 复刻提示词
```

## 开源协议

本项目基于 [MIT License](./LICENSE) 开源。

*Surface*、*Windows*、*Dolby* 均为各自权利人的注册商标。本仓库仅包含原创脚本、配置文件与声学 EQ 数值参数，不含任何专有驱动或二进制固件。
