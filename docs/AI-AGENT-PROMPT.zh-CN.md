# AI Agent 一键 100% 复刻指南

[English](./AI-AGENT-PROMPT.md) | 简体中文 | [日本語](./AI-AGENT-PROMPT.ja.md)

如果你在 Surface Pro 4（Ubuntu）上使用了本地 AI Agent（例如 Antigravity、Claude Code、Codex CLI、Gemini CLI 或 Cursor），可以直接把下面这段提示词复制发给它。AI Agent 会自动检查你这台机器的实际硬件状态、安装全部配置、适配个体差异，并逐项验证到与参考机 100% 一致的效果。

## 直接复制以下提示词发给 AI Agent

```text
请帮我把这台运行 Ubuntu（GNOME Wayland）的 Microsoft Surface Pro 4，按照 https://github.com/1548san/surface-pro-4-ubuntu-tuning 仓库中的完整方案进行 100% 复刻配置。

请严格按以下步骤执行：

1. 先检查本机硬件与系统状态（不要盲目硬编码不匹配的设备路径）：
   - 检查 Ubuntu 版本、内核（`uname -r`）、CPU 型号、内存大小、以及 Secure Boot / 内核锁定状态（`/sys/kernel/security/lockdown`）。
   - 检查是否已安装 `linux-surface` 内核和 `iptsd`。如果尚未安装，请先按 https://github.com/linux-surface/linux-surface/wiki/Installation-and-Setup 安装，并提醒我先重启进入 `linux-surface` 内核后再继续。
   - 检查本机 Marvell 88W8897 无线网卡（`11ab:2b38`）的 PCI 地址、IPTS 触摸屏设备名，以及 PipeWire/ALSA 物理扬声器节点名（`pw-dump`）。

2. 克隆仓库并执行安装：
   - 克隆 `https://github.com/1548san/surface-pro-4-ubuntu-tuning.git` 到本地目录。
   - 以当前普通桌面用户身份运行 `./install.sh --full`（切勿使用 `sudo ./install.sh`），完成与参考机一致的全套配置：
     - Wi-Fi 修复（关闭省电、关闭 PCIe ASPM L1.2、关闭随机 MAC 扫描、休眠前后安全重载网卡）
     - Realtek ALC298 声卡假插孔补丁、休眠唤醒 BIOS COEF 还原脚本、以及 PipeWire 原生独立左右 20 段扬声器 EQ（`10-speaker-eq.conf`）
     - 触摸屏 `iptsd` 精调与原始 IPTS 节点屏蔽规则
     - 电源键定制（短按锁屏、长按 >=1 秒弹关机菜单）与三档插电/电池自动调度（RAPL PL1/PL2、CPU 调度/EPP/最低频地板/C8–C10、核显频率/PM、PCIe ASPM、HWP I/O 升频）
     - 4 GB 低内存优化（`zstd` zRAM、低内存 sysctl、KSM `smart_scan` + `MemoryKSM=yes`）、TCP BBR + DoT DNS、`i915` FBC/HuC、NVMe `read_ahead_kb=256`、`preempt=full`、Chrome Wayland 触控/硬解与内存节省程序
     - GNOME 扩展（0.6x 动画加速、0.5 秒 CPU/功耗/内存桌面小组件、软键盘快捷开关、禁首字母自动大写）、高分屏缩放与 Dock 一键原生截图按钮
     - 系统与用户级无用后台服务精简、日志 30M 封顶
     - `--full` 包含的参考机附加项：4.5 GB `/swap.img` + 30 分钟 `suspend-then-hibernate`（仅在 Secure Boot 关闭时生效）、`mitigations=off`、以及关闭系统自动更新。（如果我更希望保留 Secure Boot、CPU 漏洞缓解或自动更新，请先询问我或改用 `./install.sh --all`。）

3. 处理单机硬件细节差异：
   - 如果本机 ALSA 物理扬声器节点名不是 `alsa_output.pci-0000_00_1f.3.analog-stereo`，自动修正 `~/.config/pipewire/pipewire.conf.d/10-speaker-eq.conf` 中的 `target.object`，重启 PipeWire，并确保底层物理扬声器音量为 100%、默认输出为 `speaker_eq_sink`。
   - 确认 PipeWire 默认输入麦克风为内置麦克风（`analog-input-internal-mic`）。
   - 检查 `/etc/fstab` 中根分区挂载选项，如无 `noatime` 则安全补充，并确认 `fstrim.timer` 已启用。
   - 严禁尝试已被 Surface Plundervolt 微码锁死的 `MSR 0x150` 降压。

4. 逐项验证并输出清晰的通过/异常清单：
   - `systemctl --failed` 为 0 个失败单元
   - `iw dev <wifi> get power_save` 为 `off` 且网卡 `l1_2_aspm` 为 `0`
   - `wpctl status` 显示 `Surface Pro 4 Speaker EQ` 带 `*` 号为默认输出，且内置麦克风正常可用
   - `zramctl` 显示 `zstd` 已生效，`/sys/kernel/mm/ksm/run` 为 `1`
   - `sysctl net.ipv4.tcp_congestion_control` 为 `bbr`
   - 当前插电/电池功耗墙与频率策略与 `/usr/local/sbin/auto-power-profile.sh` 一致
   - 4 个 GNOME 扩展均已在 `enabled-extensions` 中启用
   - 如启用了休眠，确认 `/etc/default/grub.d/99-hibernate.cfg` 中的 `resume=` 和 `resume_offset=` 与 `findmnt -no UUID /`、`filefrag -v /swap.img` 一致。

5. 验证全部通过后提醒我重启一次，使内核参数、声卡补丁、initramfs/dracut 休眠镜像和 GNOME 扩展全部生效。
```

## 说明

- 如果你只想安装标准优化（保留默认的 CPU 漏洞缓解、系统自动更新与原有 swap），将提示词中的 `--full` 改为 `--all` 即可。
- 如需恢复到原版 Ubuntu 状态，运行 `./uninstall.sh` 后重启即可。
