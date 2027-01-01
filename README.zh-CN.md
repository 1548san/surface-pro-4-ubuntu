# Surface Pro 4 Ubuntu 性能与触控体验优化

[English](./README.md) | 简体中文 | [日本語](./README.ja.md)

面向 **Microsoft Surface Pro 4（Ubuntu GNOME Wayland + `linux-surface`）** 的性能调优、触控体验优化与硬件修复方案，集中解决睡眠 Wi-Fi 断连、内置麦克风异常、外放音质单薄、合盖过夜掉电与 4 GB 低内存瓶颈。

本方案在 **Surface Pro 4（Core m3-6Y30 / 4 GB RAM / Ubuntu 26.04 LTS）** 上开发与验证，兼容 **Ubuntu 24.04 LTS** 及 **i5 / i7** 型号。其中低内存、系统调度、网络与平板桌面交互模块同样适用于**配置相近的其他 4 GB 内存 Ubuntu 触控平板**。

## 优化效果

以下为 4 GB 内存 Surface Pro 4 对比原版 Ubuntu 的实测与综合表现：

| 维度 | 实测 / 综合提升 | 说明 |
| :--- | :--- | :--- |
| **触控与界面响应** | **+40% ～ +60%** | 窗口切换、网页滚动与触控跟手度显著提升，插电状态消除微卡顿 |
| **应用启动速度** | **+25% ～ +40%** | 缩短应用冷/热启动延迟，常用软件二次打开更迅速 |
| **4 GB 内存多任务** | **+60% ～ +100%** | 通过高压缩比 zRAM、内存同页合并与后台精简，多标签浏览不易卡顿 |
| **插电持续性能** | **+15% ～ +25%** | 插电自动放开功耗上限并启用高性能调度；拔电自动切换平衡/省电与温控策略 |
| **1080p 视频解码** | **CPU 占用降低 40% ～ 60%** | 启用 Intel 核显硬件解码，降低播放时的发热与功耗 |
| **合盖待机续航** | **待机耗电降低 70% ～ 90%** | 合盖 30 分钟后自动转入硬盘休眠，过夜掉电从 15%–30% 降至约 0%–2% |
| **休眠唤醒 Wi-Fi** | **60–70 秒断网 → 3–5 秒恢复** | 禁用网卡省电与 ASPM L1.2 并在休眠前后安全重载驱动，消除唤醒卡死 |
| **麦克风与扬声器** | **修复失效 / 改善外放音质** | 修复内置麦克风识别与唤醒杂音；通过 PipeWire 内置 20 段 EQ 补偿外放频响 |
| **平板桌面交互** | **原生集成** | 电源键短按锁屏/长按关机菜单、顶栏软键盘开关、Dock 原生截图与系统监控小组件 |

完整参数与实测对比报表：[简体中文](./docs/BEFORE-AFTER-BENCHMARK.zh-CN.md) | [English](./docs/BEFORE-AFTER-BENCHMARK.md) | [日本語](./docs/BEFORE-AFTER-BENCHMARK.ja.md)

## 安装

### 前置条件

- Ubuntu 24.04 LTS 或 Ubuntu 26.04 LTS（GNOME Wayland）
- Surface Pro 4 需先按官方指南安装 [`linux-surface`](https://github.com/linux-surface/linux-surface/wiki/Installation-and-Setup) 内核与 `iptsd`（其他品牌平板无需此步骤）
- 启用硬盘休眠需在 UEFI 中关闭 Secure Boot

### 方式一：终端安装

以**普通桌面用户**在终端执行以下命令（请勿使用 `sudo ./install.sh`，脚本在需要特权时会自动请求认证）：

```bash
sudo apt update && sudo apt install -y git
git clone https://github.com/1548san/surface-pro-4-ubuntu.git
cd surface-pro-4-ubuntu
./install.sh
```

交互模式会逐项询问 8 个模块：按 `Enter` 安装，输入 `n` 跳过。亦可使用非交互预设：

- `./install.sh --all`：安装全部标准模块（1–7），保持原有 swap、CPU 缓解策略与系统自动更新不变
- `./install.sh --full`：应用完整参考配置（包含 30 分钟硬盘休眠、`mitigations=off` 与禁用后台自动更新）

完成后重启生效：

```bash
sudo reboot
```

缺失依赖包、PipeWire 扬声器 EQ 默认输出、Dock 截图权限及 GNOME 46–50 扩展均由脚本自动完成配置。

### 方式二：使用 AI Agent 自动部署

若本机已部署本地 AI Agent（Antigravity、Claude Code、Codex CLI、Gemini CLI、Cursor 等），可直接复制以下指南中的提示词，由 Agent 自动完成硬件检查、模块安装与逐项验证：

[AI Agent 一键复刻指南（简体中文）](./docs/AI-AGENT-PROMPT.zh-CN.md) | [English](./docs/AI-AGENT-PROMPT.md) | [日本語](./docs/AI-AGENT-PROMPT.ja.md)

### 安装验证

重启后可执行以下命令检查核心状态：

```bash
zramctl                                           # 确认 zstd zRAM 已激活
wpctl status | grep speaker_eq_sink               # 带 * 号表示扬声器 EQ 为默认输出
iw dev $(nmcli -t -f DEVICE,TYPE dev | awk -F: '$2=="wifi"{print $1;exit}') get power_save
```

### 卸载与回滚

执行卸载脚本并重启，即可还原所有系统配置、服务与 GNOME 设置：

```bash
./uninstall.sh
sudo reboot
```

## 其他 4 GB 触控平板兼容性

本项目的低内存优化、系统调度、网络配置与 GNOME 平板交互工具均不依赖特定机型，可直接用于其他 4 GB 内存的 Ubuntu 触控平板或二合一设备（如 Surface Go、Surface Pro 3/5/6/7、Lenovo Miix、ThinkPad X1 Tablet、Dell Latitude 二合一等）。

在非 Surface Pro 4 设备上运行交互式 `./install.sh`，按下表选择对应模块即可：

| 模块 | 适用范围 | 其他 4 GB 平板建议 | 说明 |
| :--- | :--- | :--- | :--- |
| **5/8 系统、低内存与网络** | 通用 | **推荐（`Y`）** | `zstd` zRAM、KSM 内存去重、低内存 `sysctl`、`preempt=full`、TCP BBR、DoT DNS、Chrome 省内存与硬解 |
| **6/8 GNOME 桌面与平板交互** | 通用 | **推荐（`Y`）** | 动画加速、桌面系统监控卡片、顶栏软键盘切换、禁用自动大写、HiDPI 缩放、Dock 原生截图按钮 |
| **7/8 精简冗余后台服务** | 通用 | **推荐（`Y`）** | 禁用云主机、虚拟机与后台索引等非必需服务并限制日志体积 |
| **8/8 `suspend-then-hibernate`** | 通用（4 GB） | **可选（`Y`）** | 需关闭 Secure Boot；内存大于 4 GB 时应按实际容量调整 `/swap.img` 大小 |
| **4/8 电源键与自动性能调度** | Intel 平台 | **可选（核对 TDP）** | 电源键脚本支持通用 `Power Button`；三档功率调度面向 Intel CPU/核显，需按机型 TDP 核对 `PL1`/`PL2` |
| **1/8 Wi-Fi（`mwifiex_pcie`）** | Marvell 88W8897 | **跳过（`n`）** | 仅适用于 Marvell `11ab:2b38` 网卡（Surface Pro 4/5/6、Book 1/2）；Intel/Realtek/高通网卡请跳过 |
| **2/8 声卡（`ALC298` + EQ）** | Surface Pro 4 专用 | **跳过（`n`）** | 引脚补丁、COEF 还原与扬声器频响曲线均针对 Surface Pro 4 硬件定制 |
| **3/8 触摸屏（`iptsd`）** | Surface IPTS 专用 | **跳过（`n`）** | 仅适用于采用 `iptsd` 的 Surface 机型；标准 HID/I2C 触摸屏设备无需安装 |

## 技术细节

### 可选安装参数

- `--setup-hibernate`：创建 4.5 GB 连续写零的 `/swap.img` 并配置 30 分钟 `suspend-then-hibernate`（自动适配 `dracut` / `initramfs-tools`）
- `--enable-mitigations-off`：在 GRUB 中追加 `mitigations=off`（降低 6 代 Skylake 漏洞缓解性能损耗，同时降低侧信道隔离保护）
- `--disable-auto-updates`：禁用 APT 定时自动更新并暂停 Snap 后台刷新（`snap refresh --hold=forever`）

### 三档自动电源与硬件调度

`power/auto-power-profile.sh` 由 `udev`（AC 插拔事件）、60 秒 `systemd` 定时器与 `systemd-sleep` 唤醒钩子触发：

| 参数 | 插电 | 电池（>= 20%） | 电池（< 20%） |
| :--- | :--- | :--- | :--- |
| `powerprofilesctl` | `performance` | `balanced` | `power-saver` |
| CPU 调度 / EPP | `performance` / `performance` | `powersave` / `balance_performance` | `powersave` / `balance_power` |
| `intel_pstate/min_perf_pct` | `60` | `18` | `18` |
| `C8 / C9 / C10` 深度休眠 | 禁用 | 启用 | 启用 |
| RAPL `PL1`（时间窗） | `22 W`（`56 s`） | `6 W`（`28 s`） | `4.5 W`（`28 s`） |
| RAPL `PL2` | `25 W` | `15 W` | `8 W` |
| Intel 核显 `gt_min_freq_mhz` / PM | `850 MHz` / `on` | `300 MHz` / `auto` | `300 MHz` / `auto` |
| PCIe ASPM 策略 | `performance` | `powersave` | `powersave` |

硬件 `PROCHOT` 保护与 `thermald` 始终保持启用。Core m3-6Y30 插电轻负载桌面下实测 `x86_pkg_temp` 约为 37–39°C。

### 扬声器声学均衡（PipeWire 原生方案）

`audio/10-speaker-eq.conf` 基于 PipeWire 内置 `libpipewire-module-filter-chain` 实现，无额外后台进程依赖：

- 前级 `-4.5 dB` 衰减（`0.5957`），防止多频段增益削波失真
- `65 Hz`（`Q = 0.707`）高通滤波，保护微型扬声器振膜
- 左右声道独立 20 段参数 EQ，输出至 `alsa_output.pci-0000_00_1f.3.analog-stereo`
- 3.5mm 耳机自动旁路（`audio/11-headphone-raw.conf` + `speaker-eq-autoswitch.service`）：插入耳机自动切至逐位直通原声（不叠加喇叭 EQ），拔出自动恢复外放 EQ，且独立记忆音量并统一 GNOME 音量弹窗样式

详细架构与手动配置说明：[简体中文](./docs/SPEAKER-EQ-GUIDE.zh-CN.md) | [English](./docs/SPEAKER-EQ-GUIDE.md) | [日本語](./docs/SPEAKER-EQ-GUIDE.ja.md)

### 目录结构

```text
.
├── install.sh                 # 模块化安装脚本（交互 / --all / --full）
├── uninstall.sh               # 回滚卸载脚本
├── wifi/                      # Marvell 88W8897 NetworkManager、modprobe、udev 与休眠钩子
├── audio/                     # ALC298 固件补丁、COEF 保存还原脚本与 PipeWire 20 段 EQ
├── touch/                     # iptsd 调优与原始 IPTS 节点屏蔽规则
├── power/                     # 电源键守护脚本、三档 RAPL/GPU/C-state 调度与休眠配置
├── system/                    # zRAM、KSM、sysctl、BBR、DoT DNS、i915、NVMe 与 Chrome 策略
├── screenshot/                # 基于 uinput 的 Dock 原生系统截图启动器
├── gnome-extensions/          # anim-speed、sysmon-desktop（CPU/功耗/内存）、osk-toggle、osk-no-autocap
└── docs/                      # 三语对比报表、扬声器 EQ 指南与 AI Agent 一键复刻指南
```

## 开源协议

本项目基于 [MIT License](./LICENSE) 开源。

*Surface*、*Windows*、*Dolby* 均为各自权利人的注册商标。本仓库仅包含原创脚本、配置文件与声学 EQ 数值参数，不含任何专有驱动或二进制固件。
