# Surface Pro 4（Ubuntu 26.04）优化前后详细对比报表

[English](./BEFORE-AFTER-BENCHMARK.md) | 简体中文 | [日本語](./BEFORE-AFTER-BENCHMARK.ja.md)

实测机型：**Microsoft Surface Pro 4**（`Intel Core m3-6Y30` 4.5W 无风扇、`4 GB` 板载 LPDDR3 / 可用 `3.8 GiB`、`128 GB` NVMe SSD、`Marvell 88W8897` 网卡、`Realtek ALC298` 声卡、`Ubuntu 26.04 LTS` GNOME 50 Wayland、`linux-surface` 7.3 内核）。

---

## 一、核心硬件与系统参数：原版默认 vs 优化后

| 子系统 / 指标 | 原版 Ubuntu 默认状态 | 完整优化后状态 | 实际体验变化 |
| :--- | :--- | :--- | :--- |
| **休眠唤醒 Wi-Fi（`mwifiex_pcie`）** | 固件崩溃超时（`Timeout cmd id = 0x10`），失灵 **60～70 秒** | 休眠前后安全重载，**3～5 秒**自动连回 | 彻底根治锁屏/休眠断网卡死 |
| **Wi-Fi 省电与 PCIe ASPM L1.2** | `Power save: on`、`l1_2_aspm = 1`、随机扫描 MAC 开启 | `Power save: off`、`l1_2_aspm = 0`、`scan-rand-mac = no` | 延迟稳定，不莫名断流 |
| **内置麦克风（`ALC298`）** | 3.5mm 假插孔（`0x18`）误检抢占，且休眠后满幅爆音（`±32768`） | `alc298-surface.fw` 消除误检 + 唤醒自动还原 BIOS COEF 寄存器 | 重启与休眠唤醒后双声道清晰收音 |
| **扬声器音质** | ALSA 原始平直输出，发闷偏小声 | PipeWire 原生 **20 段独立左右声道 EQ**（`-4.5 dB` 前级 + `65 Hz` 高通） | 接近 Windows 杜比外放质感，**0 MB** 额外常驻软件 |
| **CPU 抢占与 I/O 升频** | `PREEMPT_LAZY`、`hwp_dynamic_boost = 0`、插电仍 `powersave` | **`preempt = full`**、**`hwp_dynamic_boost = 1`**、插电 `performance` | 触控、打字、点击启动软件响应明显变脆 |
| **插电功耗墙（RAPL）** | `PL1 = 15 W`（28 秒）、`PL2 = 15 W` | **`PL1 = 22 W`（56 秒）**、**`PL2 = 25 W`**（`PROCHOT` + `thermald` 兜底） | 插电彻底不撞功耗墙，满睿频持续更久 |
| **电池功耗墙（RAPL）** | 不插电仍允许飙到 `15 W / 15 W` 发烫 | 平衡：**`6 W / 15 W`**（`balance_performance`）；<20%：**`4.5 W / 8 W`** | Race-to-Idle 快干完快休眠，轻快且省电 |
| **插电 CPU 地板与深休眠** | `min_perf_pct = 18%`，`C8/C9/C10` 开启（唤醒延迟最高 **890 µs**） | 插电：**`min_perf_pct = 60%`**、**禁用 `C8/C9/C10`**（拔电全部恢复） | 消除毫秒级唤醒微卡顿 |
| **Intel HD 515 核显（插电）** | 空闲掉至 `300 MHz` 且随时 PCIe 休眠（`auto`） | 插电：**最低 `850 MHz`**（满频 850 MHz）+ 电源管理 **`on`**（拔电回 `300 MHz/auto`） | 桌面动画、网页滚动丝滑零唤醒迟滞 |
| **PCIe ASPM 总线策略** | `default` | 插电：**`performance`**（拔电 **`powersave`**，Marvell 网卡 L1.2 保持关闭） | 消除 NVMe/核显/网卡总线唤醒延迟 |
| **4 GB 内存压缩（zRAM + KSM）** | 仅硬盘 swap（或 `lz4` 约 2.25:1） | **`zstd` zRAM 5.6 GB**（实测 **~3.4:1** 压缩比）+ **KSM `smart_scan`** | 4 GB 多开 Chrome/Electron 体感接近 6～7 GB |
| **VFS 与 NVMe 缓存** | `vfs_cache_pressure = 100`、`read_ahead_kb = 128` | **`vfs_cache_pressure = 50`**、**`read_ahead_kb = 256`**、`noatime` | 二次打开常用软件和文件访问更顺滑 |
| **网络协议栈** | TCP `cubic` + `fq_codel` + 路由器明文 DNS | **TCP `BBR` + `fq` + `tcp_fastopen = 3` + `tcp_slow_start_after_idle = 0` + DoT 加密 DNS（`1.1.1.1` / `8.8.8.8`）** | 网页打开更快，弱网抗抖动更强 |
| **开机后台服务** | 49+ 个开机系统服务（含 cloud-init、bolt、spice、apport 等） | 精简至 **37 个核心服务**、**0 失败单元**、日志封顶 `30M` | 空载更省内存，杜绝白天突发更新卡顿 |
| **合盖过夜待机** | `s2idle` 一晚掉电 **15%～30%** | **`suspend-then-hibernate`**（30 分钟秒唤醒 → 转 4.5 GB 硬盘深度休眠） | 过夜几乎 **0～2%** 掉电 |
| **桌面交互与实用工具** | 原版 `1.0x` 动画、分屏重绘、无 Dock 一键截图 | **`0.6x` 加速动画**、关分屏动画、Dock 固定透明度 `0.86`、一键原生截图、0.5s CPU/功耗/内存卡片 | 兼顾美观与平板级跟手度 |

---

## 二、综合性能与体验提升估算汇总

| 维度 | 插电（极致满血）提升 | 不插电（平衡模式）提升 | 核心贡献来源 |
| :--- | :---: | :---: | :--- |
| **CPU 纯算力 / 持续性能** | **+15% ～ +25%** | **+10% ～ +18%** | `mitigations=off`（可选）+ 插电 `22W/25W` 与 56s 窗口 |
| **日常触控 / 滚动 / 动画跟手度** | **+40% ～ +60%** | **+25% ～ +35%** | `preempt=full` + 核显 `850 MHz` + 关 `C8–C10` + `0.6x` 动画 |
| **软件冷 / 热启动速度** | **+25% ～ +40%** | **+15% ～ +25%** | `hwp_dynamic_boost=1` + 插电 `performance` + `vfs_cache_pressure=50` |
| **4 GB 多任务承载能力** | **+60% ～ +100%** | **+60% ～ +100%** | `zstd` zRAM（3.4:1）+ KSM + MGLRU + Chrome 内存节省程序 |
| **1080p 在线视频 CPU 占用** | **降低 40% ～ 60%** | **降低 40% ～ 60%** | Intel `iHD` + `i915` FBC/HuC + Chrome Wayland 零拷贝 VA-API |
| **合盖过夜待机耗电** | — | **省电 70% ～ 90%** | 30 分钟自动 `suspend-then-hibernate` |

> 实机实测：插电极致满血状态（`PL1 = 22W`、`GPU = 850 MHz`、`min_perf_pct = 60%`）下，日常桌面轻负载 CPU 封装温度仅 **37～39°C**，冷静且充裕。
