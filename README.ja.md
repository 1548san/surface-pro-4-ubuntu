<div align="center">

# Surface Pro 4 Ubuntu 最適化・ハードウェア修正スイート

**4 GB メモリの Surface Pro 4（Ubuntu）を、引っかかり・Wi-Fi 切断・音質劣化ゼロの快適な常用タブレットへ。**

[![Hardware](https://img.shields.io/badge/対象機種-Surface%20Pro%204%20(m3%20%2F%20i5%20%2F%20i7)-0078D4?style=flat-square)](https://github.com/linux-surface/linux-surface)
[![OS](https://img.shields.io/badge/OS-Ubuntu%2024.04%20%2F%2026.04%20GNOME%20Wayland-E95420?style=flat-square)](https://ubuntu.com/)
[![Audio](https://img.shields.io/badge/Audio-PipeWire%20標準%2020%20バンド%20EQ-2ea44f?style=flat-square)](./docs/SPEAKER-EQ-GUIDE.ja.md)
[![License](https://img.shields.io/badge/License-MIT-blue?style=flat-square)](./LICENSE)

[English](./README.md) · [简体中文](./README.zh-CN.md) · **日本語**

</div>

---

## ひと目でわかる：できること＆改善効果

> [!TIP]
> **追加の重い常駐アプリは一切なし。** Linux カーネル標準の `sysfs`・`systemd`・`udev`・`PipeWire` のみで完結するため、4 GB RAM でも軽快に動作します。

- **体感レスポンス +45% ～ +70%** — `preempt=full`、`hwp_dynamic_boost=1`、AC 時 GPU `800 MHz` 固定＋`C8–C10` 無効、`0.6x` 高速アニメーション
- **4 GB マルチタスク耐性 +60% ～ +100%** — `zstd` zRAM（実測 **3.4:1** 圧縮）+ Linux KSM + MGLRU + Chrome 省メモリ
- **Wi-Fi・内蔵マイク不具合を根本修正** — スリープ復帰 Wi-Fi が **約 3 秒** で復帰（標準は 60〜70 秒停止）；ALC298 誤検出・復帰後爆音を完全解消
- **Windows 相当のスピーカー音質をメモリ増加 0 MB で再現** — PipeWire ネイティブ **L/R 独立 20 バンド EQ**（`-4.5 dB` + `65 Hz` HPF）
- **一晩スリープ消費電力 -70% ～ -90%** — 30 分後に自動で休止状態へ移行する `suspend-then-hibernate`

---

## 最適化前後の比較サマリー

| 項目 | 標準 Ubuntu | 本スイート適用後 | 期待できる改善 |
| :--- | :--- | :--- | :---: |
| **スリープ復帰 Wi-Fi** | ファームウェア異常（約 60〜70 秒切断） | スリープ前後リロード・省電力＆ASPM L1.2 無効 | **約 3 秒で自動再接続** |
| **内蔵マイク（ALC298）** | 誤検出切替・復帰後 `±32768` ノイズ | `alc298-surface.fw` + BIOS COEF 自動復元 | **常にクリアに集音** |
| **スピーカー音質** | 平坦で小さい素の ALSA 出力 | PipeWire 標準 20 バンド L/R EQ（追加アプリ 0） | **厚み・明瞭感が大幅向上** |
| **UI・タッチ応答** | `PREEMPT_LAZY`・GPU `300 MHz`・`1.0x` | `preempt=full`・AC GPU `800 MHz`・`C8–C10` OFF・`0.6x` | **+40% ～ +60%（AC 時）** |
| **アプリ起動速度** | `hwp_dynamic_boost=0`・`vfs=100` | `hwp_dynamic_boost=1`・AC `performance`・`vfs=50` | **+25% ～ +40%** |
| **4 GB マルチタスク** | ディスク swap / `lz4`・49+ サービス | `zstd` zRAM（3.4:1）+ KSM + 必須 37 サービス | **+60% ～ +100%** |
| **1080p 動画再生** | CPU ソフトデコード負荷大 | Intel `iHD` + `i915` FBC/HuC + ゼロコピー VA-API | **CPU 負荷 -40%～-60%** |
| **一晩スリープ消費** | `s2idle` で一晩 15〜30% 減少 | 30 分後自動 `suspend-then-hibernate` | **消費電力 -70%～-90%** |

📊 **16 項目の詳細な実測比較レポート**：[日本語レポート](./docs/BEFORE-AFTER-BENCHMARK.ja.md) · [English Report](./docs/BEFORE-AFTER-BENCHMARK.md) · [简体中文报表](./docs/BEFORE-AFTER-BENCHMARK.zh-CN.md)

---

## 3 段階・自動電源＆ハードウェア制御

AC アダプタ着脱・バッテリー残量に応じてリアルタイム切替（`power/auto-power-profile.sh`）：

| 項目 | AC 充電中（最大性能） | バッテリー ≥ 20%（Race-to-Idle） | バッテリー < 20%（省電力） |
| :--- | :--- | :--- | :--- |
| **電源プロファイル** | `performance` | `balanced` | `power-saver` |
| **CPU ガバナー / EPP** | `performance` / `performance` | `powersave` / `balance_performance` | `powersave` / `power` |
| **CPU 最小性能下限** | **60%** | 18% | 18% |
| **ディープアイドル (`C8–C10`)** | **無効（低遅延）** | 有効（省電力） | 有効（省電力） |
| **持続電力制限 (`PL1`)** | **22 W（56 秒）** | **7 W（28 秒）** | **4.5 W（28 秒）** |
| **瞬間ブースト (`PL2`)** | **25 W** | **15 W** | **8 W** |
| **Intel GPU 下限 / PM** | **800 MHz / `on`** | 300 MHz / `auto` | 300 MHz / `auto` |
| **PCIe ASPM ポリシー** | **`performance`** | `default` | `default` |

> [!NOTE]
> ハードウェアの `PROCHOT` 過熱保護と `thermald` は常時有効です。ファンレス Core m3-6Y30 での AC 最大性能・通常作業時実測温度は **37〜39°C** です。

---

## Windows 相当スピーカー音質のゼロ負荷再現

EasyEffects（約 400 MB）を使わず、PipeWire 標準の `libpipewire-module-filter-chain`（`audio/10-speaker-eq.conf`）だけで **-4.5 dB プリアンプ → 65 Hz ハイパス保護 → L/R 独立 20 バンド EQ** を実現しています。

📖 **詳しい仕組みと再現手順**：[スピーカー EQ 再現ガイド（日本語）](./docs/SPEAKER-EQ-GUIDE.ja.md) · [English Guide](./docs/SPEAKER-EQ-GUIDE.md) · [简体中文指南](./docs/SPEAKER-EQ-GUIDE.zh-CN.md)

---

## クイックスタート

### 事前準備
1. Ubuntu デスクトップ（**Ubuntu 26.04 LTS / GNOME 50 Wayland** で実機検証済み、24.04+ 対応）。
2. [`linux-surface`](https://github.com/linux-surface/linux-surface) カーネル、`iptsd`、`libwacom-surface`、`intel-media-va-driver-non-free`。
3. 休止状態を使う場合は Surface UEFI で Secure Boot を無効化。

### インストール

```bash
git clone https://github.com/1548san/surface-pro-4-ubuntu-tuning.git
cd surface-pro-4-ubuntu-tuning

# 対話形式でモジュールを選択して適用（推奨）
./install.sh

# または標準モジュールを一括適用
./install.sh --all
```

任意オプション（明示指定時のみ適用）：
- `--setup-hibernate` — 4.5 GB ゼロ埋め `/swap.img` を作成し 30 分後 `suspend-then-hibernate` を有効化
- `--enable-mitigations-off` — GRUB に `mitigations=off` を追加（第 6 世代 Skylake で CPU 負荷約 10〜15% 軽減）
- `--disable-auto-updates` — APT 自動更新の停止と Snap 自動更新の無期限保留

### アンインストール

```bash
./uninstall.sh
```

---

## ディレクトリ構成

```text
.
├── install.sh / uninstall.sh   # モジュール選択インストーラー & 完全復元スクリプト
├── wifi/                       # Marvell 88W8897 省電力無効化・ASPM L1.2・スリープフック
├── audio/                      # Realtek ALC298 誤検出/COEF 復元 + PipeWire 20 バンド EQ
├── touch/                      # iptsd 調整・生 IPTS デバイス無効化
├── power/                      # 電源ボタン短/長押し、3 段階 RAPL/GPU/C-state 制御、休止設定
├── system/                     # zstd zRAM、KSM、sysctl、BBR、DoT DNS、i915、Chrome 省メモリ
├── screenshot/                 # Dock 1 タップ標準スクリーンショット起動（uinput PrtSc）
├── gnome-extensions/           # アニメーション高速化(0.6x)、CPU/電力/メモリ監視、OSK 補助
└── docs/                       # 日・英・中の比較レポート & スピーカー EQ 再現ガイド
```

---

## 免責事項・ライセンス

- **Surface Pro 4（Core m3-6Y30 / 4 GB RAM / Ubuntu 26.04 LTS / `linux-surface` 7.3）** にて実機検証済み。GPU 最大周波数は自動取得するため **i5 / i7** モデルでも安全に動作します。
- *Surface*・*Windows*・*Dolby* は各社の登録商標です。本リポジトリにはオリジナルのスクリプト・設定・数値 EQ のみを収録しています。
- [MIT License](./LICENSE)
