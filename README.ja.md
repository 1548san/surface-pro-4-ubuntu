# Surface Pro 4 Ubuntu 最適化・ハードウェア修正スイート

<p align="center">
  <a href="./README.md">English</a> | <a href="./README.zh-CN.md">简体中文</a> | <b>日本語</b>
</p>

**Microsoft Surface Pro 4**（Ubuntu GNOME Wayland + `linux-surface` カーネル）向けに実機検証済みの、軽量・モジュール式システム最適化＆ハードウェア修正セットです（特に **4 GB RAM / Core m3-6Y30 ファンレスモデル** での快適動作を徹底追求しており、i5 / i7 モデルにも対応しています）。

Surface Pro 4 の Linux 環境で頻発する問題（スリープ復帰後の Wi-Fi 切断・フリーズ、Realtek ALC298 マイクの誤検出・復帰後無音、Windows 版 Dolby オーディオ非搭載によるスカスカなスピーカー音質、`s2idle` 一晩放置でのバッテリー異常消費、4 GB メモリでの引っかかり）を、**余計な常駐アプリを一切入れず**にまとめて解決します。

---

## 標準 Ubuntu との比較（推定改善効果）

| 項目 | AC 充電中（最大性能） | バッテリー駆動（バランス） | 主な最適化内容 |
| :--- | :---: | :---: | :--- |
| **Wi-Fi 安定性** | 復帰後すぐ再接続 | 復帰後すぐ再接続 | Marvell 88W8897 省電力無効化（`zz-` 優先順）、`disable_auto_ds=1`、PCIe ASPM L1.2 無効化、スリープ前後リロード |
| **オーディオ＆マイク** | 安定集音 + 補正 EQ | 安定集音 + 補正 EQ | ALC298 `0x18` 誤検出修正（`alc298-surface.fw`）、BIOS COEF 保存/復元、**PipeWire ネイティブ 20 バンド L/R EQ** |
| **UI・タッチ応答性** | **+40% ～ +60%** | **+25% ～ +35%** | `preempt=full`、`hwp_dynamic_boost=1`、`iptsd` 調整、AC 時 GPU `800 MHz` 下限、`C8–C10` 無効化、アニメーション `0.6x` |
| **4 GB マルチタスク** | **+60% ～ +100%** | **+60% ～ +100%** | `zstd` zRAM（実測約 3.4:1 圧縮）、Linux KSM（`smart_scan` + `MemoryKSM=yes`）、MGLRU、`vfs_cache_pressure=50`、Chrome 省メモリ |
| **動画ハードウェア再生** | **CPU 負荷 -40%～-60%** | **CPU 負荷 -40%～-60%** | Intel `iHD` + `i915` FBC/HuC + Chrome Wayland ゼロコピー VA-API |
| **一晩スリープ消費電力** | — | **消費電力 -70%～-90%** | `suspend-then-hibernate`（30 分間は即復帰 → 以降自動で休止状態へ移行） |

---

## 3 段階・自動電源＆ハードウェア制御

`power/auto-power-profile.sh`（`udev` + `systemd` タイマー + スリープ復帰フック連携）により、AC アダプタの着脱やバッテリー残量に応じて自動で切り替わります：

| 項目 | AC 充電中（最大性能） | バッテリー 20% 以上（バランス・Race-to-Idle） | バッテリー 20% 未満（省電力） |
| :--- | :--- | :--- | :--- |
| **電源プロファイル** | `performance` | `balanced` | `power-saver` |
| **CPU ガバナー / EPP** | `performance` / `performance` | `powersave` / `balance_performance` | `powersave` / `power` |
| **CPU 最小性能下限** | **60%** | 18% | 18% |
| **ディープアイドル (`C8/C9/C10`)** | **無効（低遅延）** | 有効（省電力） | 有効（省電力） |
| **持続電力制限 (`PL1`)** | **22 W（56 秒）** | **7 W（28 秒）** | **4.5 W（28 秒）** |
| **瞬間ブースト (`PL2`)** | **25 W** | **15 W** | **8 W** |
| **Intel GPU 下限 / PM** | **800 MHz / `on`** | 300 MHz / `auto` | 300 MHz / `auto` |
| **PCIe ASPM ポリシー** | **`performance`** | `default` | `default` |

> ハードウェアの `PROCHOT` 過熱保護と `thermald` は常に有効のまま動作するため安全です。

---

## Linux で Windows 版 Dolby 相当のスピーカー音質を再現する

標準状態の Linux では、Windows 側で適用されている Surface Pro 4 筐体専用の音響補正（Dolby Audio / DAX2）が無効なため、前面スピーカーの音が小さく軽く聞こえます。

本リポジトリでは、**追加アプリ不要・常駐メモリ増加ほぼゼロの PipeWire ネイティブ `filter-chain`**（`audio/10-speaker-eq.conf`）を収録しています：
- `-4.5 dB` クリップ防止プリアンプ（`0.5957`）
- `65 Hz`（`Q = 0.707`）低域保護ハイパスフィルタ（音割れ防止）
- Surface Pro 4 スピーカー特性に合わせた **左 20 バンド + 右 20 バンド独立パラメトリック EQ**

📖 **詳細な再現手順と仕組みはこちら**：[スピーカー EQ 再現ガイド（日本語）](./docs/SPEAKER-EQ-GUIDE.ja.md) | [English Guide](./docs/SPEAKER-EQ-GUIDE.md) | [简体中文指南](./docs/SPEAKER-EQ-GUIDE.zh-CN.md)

---

## リポジトリ構成

```text
.
├── install.sh                 # モジュール選択式インストーラー
├── uninstall.sh               # クリーンなアンインストール／復元スクリプト
├── wifi/                      # Marvell 88W8897 省電力無効化・ASPM L1.2・スリープフック
├── audio/                     # Realtek ALC298 誤検出修正・COEF 復元 + PipeWire 20 バンド EQ
├── touch/                     # iptsd 感度/パームリジェクション調整・生デバイス無効化
├── power/                     # 電源ボタン短押しロック/長押し電源メニュー、3 段階 RAPL/GPU 制御、休止設定
├── system/                    # zstd zRAM、KSM、sysctl、BBR、DoT DNS、i915、Chrome 省メモリポリシー
├── screenshot/                # Dock 1 タップ標準スクリーンショット起動（uinput PrtSc）
├── gnome-extensions/          # アニメーション高速化、デスクトップ監視（CPU 電力 W 表示）、OSK 補助
└── docs/                      # 日・英・中の 3 言語スピーカー EQ 再現ガイド
```

---

## クイックスタート

### 事前準備
1. Ubuntu をインストール（**Ubuntu 26.04 LTS / GNOME 50 Wayland** で実機検証済み、Ubuntu 24.04+ にも対応）。
2. [`linux-surface`](https://github.com/linux-surface/linux-surface) カーネル、`iptsd`、`libwacom-surface`、`intel-media-va-driver-non-free` を導入。
3. `suspend-then-hibernate`（休止状態）を使う場合は、Surface UEFI で Secure Boot を無効にしてください。

### インストール

```bash
git clone https://github.com/1548san/surface-pro-4-ubuntu-tuning.git
cd surface-pro-4-ubuntu-tuning

# 対話形式で必要なモジュールを選んで導入（推奨）
./install.sh

# 標準モジュールをまとめて導入
./install.sh --all
```

任意の上級オプション（明示的に指定した場合のみ適用）：
- `--enable-mitigations-off`: GRUB に `mitigations=off` を追加（第 6 世代 Skylake で CPU 負荷を約 10〜15% 軽減。セキュリティ緩和策とのトレードオフあり）。
- `--disable-auto-updates`: APT 自動更新を無効化し、Snap の自動リフレッシュを無期限保留（`snap refresh --hold=forever`）。
- `--setup-hibernate`: 4.5 GB のゼロ埋め `/swap.img` を作成し、`resume` と 30 分後 `suspend-then-hibernate` を設定。

### アンインストール

```bash
./uninstall.sh
```

---

## 免責事項・ライセンス

- **Surface Pro 4（Core m3-6Y30 / 4 GB RAM / Ubuntu 26.04 LTS / `linux-surface` 7.3）** にて実機検証済みです。GPU 上限周波数などは自動で読み取るため、**i5 / i7** モデルでも安全に動作します。
- *Surface*、*Windows*、*Dolby* は各社の登録商標です。本リポジトリはオープンソースのスクリプト、設定ファイル、および音響 EQ 数値のみを配布しており、プロプライエタリなバイナリやファームウェアは一切含みません。
- [MIT License](./LICENSE) の下で公開されています。
