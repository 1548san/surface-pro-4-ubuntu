# surface-pro-4-ubuntu-tuning

[English](./README.md) | 简体中文 | [日本語](./README.ja.md)

适用于 **Microsoft Surface Pro 4**（Ubuntu GNOME Wayland + `linux-surface`）的系统配置、硬件问题修复与性能调优脚本集。

本仓库在 **Surface Pro 4（Core m3-6Y30、4 GB LPDDR3、128 GB NVMe、Ubuntu 26.04 LTS、GNOME 50 Wayland、`linux-surface` 7.3）** 上完成开发与实测。功耗与核显频率脚本会自动读取当前硬件上限，同时兼容 i5 / i7 型号。

## 背景与解决的问题

Surface Pro 4 直接安装原版 Ubuntu 后，通常会遇到以下硬件与系统问题：

- **Marvell 88W8897（`mwifiex_pcie`）无线网卡**：在开启 Wi-Fi 省电或 PCIe ASPM L1.2 时，`s2idle` 休眠唤醒后固件频繁超时（`Timeout cmd id = 0x10` / `FW is in bad state`），断网约 60–70 秒甚至无法恢复。
- **Realtek ALC298 声卡与麦克风**：3.5mm 麦克风引脚（`0x18`）在未插耳机时误报插入导致内置麦克风（`0x12`）不可用；进入 `s2idle` 休眠后 BIOS 初始化的引脚与 COEF 寄存器被清空，唤醒后录音异常或无声。
- **内置扬声器音质**：缺少 Windows 驱动中针对 Surface Pro 4 腔体调校的分声道均衡曲线，直出声音偏小且单薄。
- **待机耗电**：设备在 Linux 下仅支持 `s2idle`，合盖过夜耗电约 15%–30%。
- **4 GB 内存压力**：默认磁盘 swap 与较多后台服务在多开浏览器和 Electron 应用时容易卡顿。

本仓库全部通过 Linux 原生配置文件（`conf.d`、`udev`、`systemd`、`PipeWire`）实现，不依赖额外图形化常驻后台软件。

## 优化前后对比

以下为 Surface Pro 4（Core m3-6Y30、4 GB 内存、Ubuntu 26.04 LTS）实测结果：

| 项目 | 原版 Ubuntu 默认 | 应用本配置后 |
| :--- | :--- | :--- |
| `s2idle` 唤醒后 Wi-Fi | 固件超时卡死（约 60–70 秒断网） | 休眠前后安全重载 `mwifiex_pcie`（约 3–5 秒重连） |
| Wi-Fi 省电 / ASPM L1.2 | `on` / `1` | `off` / `0`（同时设置 `scan-rand-mac = no`） |
| 内置麦克风（`ALC298`） | `0x18` 误检抢占；唤醒后爆音或无声 | `alc298-surface.fw` 修复 + 唤醒还原 BIOS COEF |
| 扬声器调音 | ALSA 原始平直输出 | PipeWire 原生独立左/右 20 段 EQ |
| 内存压缩 | 仅硬盘 swap 或 `lz4`（约 2.25:1） | `zstd` zRAM（实测约 3.4:1）+ KSM `smart_scan` |
| 内核抢占 / I/O 睿频 | `PREEMPT_LAZY`、`hwp_dynamic_boost = 0` | `preempt=full`、`hwp_dynamic_boost = 1` |
| 网络协议栈 | TCP `cubic` + 路由器明文 DNS | TCP `BBR` + `fq` + `tcp_fastopen = 3` + DoT 加密 DNS |
| 开机系统服务 | 49+ 个服务 | 37 个核心服务（0 失败单元），日志上限 30M |
| 合盖过夜耗电 | 约 15%–30%（`s2idle`） | 约 0%–2%（30 分钟后 `suspend-then-hibernate`） |

完整参数与实测数据对比见：[简体中文](./docs/BEFORE-AFTER-BENCHMARK.zh-CN.md) | [English](./docs/BEFORE-AFTER-BENCHMARK.md) | [日本語](./docs/BEFORE-AFTER-BENCHMARK.ja.md)

## 自动电源与硬件调度

`power/auto-power-profile.sh` 通过 `udev`（插拔电源事件）、`systemd` 定时器（每 60 秒）与 `systemd-sleep` 唤醒钩子自动切换以下三档配置：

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

为避免引入 EasyEffects 等额外后台进程，`audio/10-speaker-eq.conf` 直接使用 PipeWire 内置的 `libpipewire-module-filter-chain` 实现扬声器声学补偿：

- 前级 `-4.5 dB` 衰减（`0.5957`），防止多频段增益导致削波失真
- `65 Hz`（`Q = 0.707`）高通滤波，保护微型扬声器振膜
- 左右声道独立 20 段参数 EQ，输出至 `alsa_output.pci-0000_00_1f.3.analog-stereo`

详细信号链说明与手动部署步骤见：[简体中文](./docs/SPEAKER-EQ-GUIDE.zh-CN.md) | [English](./docs/SPEAKER-EQ-GUIDE.md) | [日本語](./docs/SPEAKER-EQ-GUIDE.ja.md)

## 安装方法

### 准备工作

- Ubuntu 24.04 LTS 或 Ubuntu 26.04 LTS（GNOME Wayland 桌面）
- 已按照官方指南安装 [`linux-surface`](https://github.com/linux-surface/linux-surface/wiki/Installation-and-Setup) 内核与 `iptsd` 触控驱动
- 如需启用硬盘休眠，须先在 Surface UEFI 中关闭 Secure Boot

### 第一步：下载并运行安装脚本

打开终端，直接以**当前普通用户**执行以下命令（请勿使用 `sudo ./install.sh`，脚本在需要权限时会自动提示输入密码）：

```bash
sudo apt update && sudo apt install -y git
git clone https://github.com/1548san/surface-pro-4-ubuntu-tuning.git
cd surface-pro-4-ubuntu-tuning
./install.sh
```

脚本会逐项询问 8 个模块：直接按回车安装，输入 `n` 跳过。如果希望一键安装全部标准模块：

```bash
./install.sh --all
```

脚本会自动补齐缺失依赖（`systemd-zram-generator`、`intel-media-va-driver-non-free`），并自动将扬声器 EQ 设为默认输出、兼容 GNOME 46–50 扩展。

### 第二步：重启并检查

```bash
sudo reboot
```

重启后，可在终端运行以下三条命令确认核心项目已生效：

```bash
zramctl                                           # 查看 zstd zRAM 是否启用
wpctl status | grep -A 5 "Sinks:"                 # 确认 Surface Pro 4 Speaker EQ 为默认输出
iw dev $(nmcli -t -f DEVICE,TYPE dev | awk -F: '$2=="wifi"{print $1;exit}') get power_save
```

### 可选参数

以下选项默认关闭，有需要时可附加在 `./install.sh` 后运行：

- `--setup-hibernate`：创建 4.5 GB 连续写零的 `/swap.img` 并配置 30 分钟 `suspend-then-hibernate`（自动适配 `dracut` 或 `initramfs-tools`）。
- `--enable-mitigations-off`：在 GRUB 中添加 `mitigations=off`（降低 6 代 Skylake 漏洞缓解性能开销，同时降低侧信道隔离保护）。
- `--disable-auto-updates`：关闭 APT 定时自动更新并执行 `snap refresh --hold=forever`。

### 卸载与回滚

```bash
./uninstall.sh
sudo reboot
```

## 目录结构

```text
.
├── install.sh                 # 模块化安装脚本
├── uninstall.sh               # 回滚卸载脚本
├── wifi/                      # Marvell 88W8897 NetworkManager、modprobe、udev 与休眠钩子
├── audio/                     # ALC298 固件补丁、COEF 保存还原脚本与 PipeWire 20 段 EQ
├── touch/                     # iptsd 调优与原始 IPTS 节点屏蔽规则
├── power/                     # 电源键守护脚本、三档 RAPL/GPU/C-state 调度与休眠配置
├── system/                    # zRAM、KSM、sysctl、BBR、DoT DNS、i915、NVMe 与 Chrome 策略
├── screenshot/                # 基于 uinput 的 Dock 原生系统截图启动器
├── gnome-extensions/          # anim-speed、sysmon-desktop（CPU/功耗/内存）、osk-toggle、osk-no-autocap
└── docs/                      # 中/英/日三语对比报表与扬声器 EQ 指南
```

## 开源协议

本项目基于 [MIT License](./LICENSE) 开源。

*Surface*、*Windows*、*Dolby* 均为各自权利人的注册商标。本仓库仅包含原创脚本、配置文件与声学 EQ 数值参数，不含任何专有驱动或二进制固件。
