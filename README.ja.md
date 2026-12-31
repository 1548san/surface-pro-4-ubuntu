# surface-pro-4-ubuntu-tuning

[English](./README.md) | [简体中文](./README.zh-CN.md) | 日本語

**Microsoft Surface Pro 4（Ubuntu GNOME Wayland + `linux-surface`）** 向けのハードウェア不具合修正、スピーカー音響補正、電源チューニング、および低メモリ環境最適化セットです。

**Surface Pro 4（Core m3-6Y30、4 GB RAM、128 GB NVMe、Ubuntu 26.04 LTS、GNOME 50 Wayland、`linux-surface` 7.3）** にて開発・検証済み。**Ubuntu 24.04 LTS（GNOME 46）** および **i5 / i7** モデルでも利用できます（CPU・GPU 上限は実行時に自動取得）。

## 何が改善するか（実測と体感目安）

4 GB RAM / Core m3-6Y30 実機における標準 Ubuntu との比較：

| 分野 | 改善目安 | 日常利用での変化 |
| :--- | :--- | :--- |
| **タッチ・スクロール・UI 応答** | **+40% ～ +60%** | `preempt=full`、AC 時 GPU `800 MHz` 下限、C8–C10 復帰遅延排除、`0.6x` アニメーション |
| **アプリ起動速度** | **+25% ～ +40%** | `hwp_dynamic_boost=1`、AC 時 `performance`、`vfs_cache_pressure=50`、NVMe 調整 |
| **4 GB メモリでの同時作業** | **+60% ～ +100%** | `zstd` zRAM（実測 ~3.4:1 圧縮）、KSM 重複ページ統合、Chrome メモリセーバー、常駐削減 |
| **AC 接続時の持続 CPU 性能** | **+15% ～ +25%** | AC 電力上限を `22 W` / `25 W`（`56 s` 窓）へ拡大、任意の `mitigations=off` |
| **1080p 動画再生時 CPU 負荷** | **40% ～ 60% 削減** | Intel `iHD` VA-API ハードウェア再生、`i915` FBC/HuC、Chrome Wayland ゼロコピー |
| **一晩スリープ時の消費電力** | **70% ～ 90% 削減** | `s2idle` の約 15–30% から約 0–2% へ（30 分後 `suspend-then-hibernate`） |
| **スリープ復帰後の Wi-Fi** | **60–70 秒不通 → 3–5 秒** | `mwifiex` 省電力・ASPM L1.2 無効化およびスリープ前後での安全な再読込 |
| **マイク・内蔵スピーカー** | **不具合/平坦 → Windows 相当** | ALC298 誤検出と復帰ノイズ修正、PipeWire 標準の左右独立 20 バンド EQ |

詳細なパラメータ・実測レポート：[日本語](./docs/BEFORE-AFTER-BENCHMARK.ja.md) | [English](./docs/BEFORE-AFTER-BENCHMARK.md) | [简体中文](./docs/BEFORE-AFTER-BENCHMARK.zh-CN.md)

## クイックスタート

### 準備

- Ubuntu 24.04 LTS または Ubuntu 26.04 LTS（GNOME Wayland）
- 公式手順に沿って [`linux-surface`](https://github.com/linux-surface/linux-surface/wiki/Installation-and-Setup) カーネルおよび `iptsd` を導入済みであること
- 休止状態を使う場合のみ、Surface UEFI で Secure Boot を無効化しておくこと

### 方法 A：端末から直接インストール

**通常のデスクトップユーザー**で端末を開き実行します（`sudo ./install.sh` とは実行しないでください。必要な箇所でパスワード入力を求められます）：

```bash
sudo apt update && sudo apt install -y git
git clone https://github.com/1548san/surface-pro-4-ubuntu-tuning.git
cd surface-pro-4-ubuntu-tuning

# モジュールごとに選択して導入（Enter で導入、n でスキップ）
./install.sh

# またはリファレンス環境と 100% 同じ構成を一括導入
./install.sh --full
```

完了後に 1 回再起動します：

```bash
sudo reboot
```

主なオプション：

- `./install.sh --all`：標準モジュール（1〜7）を対話なしで一括導入（スワップ・CPU 緩和策・自動更新は変更しません）。
- `./install.sh --full`：**リファレンス機と 100% 同一構成**を適用（`--all` + `--setup-hibernate` + `--enable-mitigations-off` + `--disable-auto-updates`）。
- 個別オプション：
  - `--setup-hibernate`：4.5 GB のゼロ埋め `/swap.img` を作成し、30 分後 `suspend-then-hibernate` を有効化（`dracut` / `initramfs-tools` 自動判別）。
  - `--enable-mitigations-off`：GRUB に `mitigations=off` を追加（第 6 世代 Skylake の緩和策オーバーヘッドを削減しますが、サイドチャネル分離は低下します）。
  - `--disable-auto-updates`：APT 自動更新を無効化し、`snap refresh --hold=forever` を設定。

不足パッケージ（`systemd-zram-generator`・`intel-media-va-driver-non-free`）の補完、PipeWire 既定スピーカー EQ 切替、Dock スクリーンショット用 sudoers 設定、および GNOME 46〜50 拡張の有効化は自動で行われます。

### 方法 B：AI エージェントで 100% 自動再現

Surface Pro 4 上でローカル AI エージェント（Antigravity、Claude Code、Codex CLI、Gemini CLI、Cursor など）を利用している場合は、専用プロンプトをそのまま貼り付けるだけで機種差分の確認から導入・全項目検証まで自動で完了します。

コピー用プロンプト：
[AI Agent 1:1 再現ガイド（日本語）](./docs/AI-AGENT-PROMPT.ja.md) | [English](./docs/AI-AGENT-PROMPT.md) | [简体中文](./docs/AI-AGENT-PROMPT.zh-CN.md)

### 再起動後の確認

```bash
zramctl                                           # zstd zRAM の有効確認
wpctl status | grep -A 5 "Sinks:"                 # Surface Pro 4 Speaker EQ が既定（*）か確認
iw dev $(nmcli -t -f DEVICE,TYPE dev | awk -F: '$2=="wifi"{print $1;exit}') get power_save
```

### アンインストール

標準の Ubuntu 設定へ戻す場合：

```bash
./uninstall.sh
sudo reboot
```

## 自動電源・ハードウェア制御

`power/auto-power-profile.sh` は `udev`（AC 着脱）、60 秒間隔の `systemd` タイマー、および `systemd-sleep` 復帰フックから実行されます：

| パラメータ | AC 接続時 | バッテリー（>= 20%） | バッテリー（< 20%） |
| :--- | :--- | :--- | :--- |
| `powerprofilesctl` | `performance` | `balanced` | `power-saver` |
| CPU ガバナー / EPP | `performance` / `performance` | `powersave` / `balance_performance` | `powersave` / `power` |
| `intel_pstate/min_perf_pct` | `60` | `18` | `18` |
| `C8 / C9 / C10` アイドル状態 | 無効 | 有効 | 有効 |
| RAPL `PL1`（時間窓） | `22 W`（`56 s`） | `7 W`（`28 s`） | `4.5 W`（`28 s`） |
| RAPL `PL2` | `25 W` | `15 W` | `8 W` |
| Intel GPU `gt_min_freq_mhz` / PM | `800 MHz` / `on` | `300 MHz` / `auto` | `300 MHz` / `auto` |
| PCIe ASPM ポリシー | `performance` | `default` | `default` |

ハードウェアの `PROCHOT` 保護と `thermald` は常時有効です。Core m3-6Y30 の AC 軽負荷時における実測パッケージ温度は 37〜39°C です。

## スピーカー音響補正（PipeWire 標準機能）

EasyEffects などの外部 DSP デーモンを用いず、`audio/10-speaker-eq.conf` により PipeWire 標準の `libpipewire-module-filter-chain` を構成します：

- クリップ防止用 `-4.5 dB` プリアンプ（`0.5957`）
- 小型スピーカー保護用 `65 Hz`（`Q = 0.707`）ハイパスフィルタ
- `alsa_output.pci-0000_00_1f.3.analog-stereo` へ接続する左右独立 20 バンドパラメトリック EQ

構成詳細と手動設定手順：[日本語](./docs/SPEAKER-EQ-GUIDE.ja.md) | [English](./docs/SPEAKER-EQ-GUIDE.md) | [简体中文](./docs/SPEAKER-EQ-GUIDE.zh-CN.md)

## ディレクトリ構成

```text
.
├── install.sh                 # モジュール式インストーラー（対話 / --all / --full）
├── uninstall.sh               # ロールバックスクリプト
├── wifi/                      # Marvell 88W8897 NetworkManager・modprobe・udev・スリープフック
├── audio/                     # ALC298 パッチ・COEF 保存復元スクリプト・PipeWire 20 バンド EQ
├── touch/                     # iptsd 設定・生 IPTS 無効化ルール
├── power/                     # 電源ボタン制御、3 段階 RAPL/GPU/C-state 制御、休止設定
├── system/                    # zRAM、KSM、sysctl、BBR、DoT DNS、i915、NVMe、Chrome ポリシー
├── screenshot/                # uinput による Dock 標準スクリーンショット起動
├── gnome-extensions/          # anim-speed、sysmon-desktop（CPU/W/RAM）、osk-toggle、osk-no-autocap
└── docs/                      # 三言語比較レポート、スピーカー EQ ガイド、AI Agent 1:1 再現プロンプト
```

## ライセンス

[MIT License](./LICENSE)

*Surface*、*Windows*、*Dolby* は各社の登録商標です。本リポジトリには独自スクリプト、設定ファイル、および数値 EQ パラメータのみが含まれます。
