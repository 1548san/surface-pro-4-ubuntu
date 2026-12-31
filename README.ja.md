# surface-pro-4-ubuntu-tuning

[English](./README.md) | [简体中文](./README.zh-CN.md) | 日本語

**Microsoft Surface Pro 4**（Ubuntu GNOME Wayland + `linux-surface`）向けのシステム設定、ハードウェア不具合修正、および電源チューニング用スクリプト集です。

**Surface Pro 4（Core m3-6Y30、4 GB LPDDR3、128 GB NVMe、Ubuntu 26.04 LTS、GNOME 50 Wayland、`linux-surface` 7.3）** にて開発・検証を行っています。GPU 周波数上限などは実行時に自動取得するため、i5 / i7 モデルでも利用可能です。

## 概要と対象課題

Surface Pro 4 に標準状態の Ubuntu を導入した場合、以下のハードウェア固有の問題が発生します。

- **Marvell 88W8897（`mwifiex_pcie`）Wi-Fi**：Wi-Fi 省電力や PCIe ASPM L1.2 が有効な場合、`s2idle` 復帰後にファームウェアがタイムアウト（`Timeout cmd id = 0x10` / `FW is in bad state`）し、約 60〜70 秒間通信不能になります。
- **Realtek ALC298 オーディオ**：3.5mm マイク端子（`0x18`）が未接続でも接続扱いとなり内蔵マイク（`0x12`）が無効化される問題、および `s2idle` 復帰後に BIOS 初期設定のピン／COEF 値が消失する問題があります。
- **内蔵ステレオスピーカー**：Windows ドライバ側で適用される筐体向け音響補正がないため、標準出力では音量が小さく平坦に聞こえます。
- **スリープ時バッテリー消費**：`s2idle` のみのため一晩放置で約 15〜30% 消費します。
- **4 GB メモリ環境**：標準のスワップ設定と常駐サービス構成では、ブラウザや Electron アプリ併用時にメモリ逼迫が起きやすくなります。

本リポジトリは追加の GUI 常駐ソフトを使用せず、Linux 標準の設定ファイル（`conf.d`・`udev`・`systemd`・`PipeWire`）のみでこれらに対処します。

## 適用前後の比較

Surface Pro 4（Core m3-6Y30、4 GB RAM、Ubuntu 26.04 LTS）での実測値：

| 項目 | 標準 Ubuntu | 適用後 |
| :--- | :--- | :--- |
| `s2idle` 復帰後の Wi-Fi | ファームウェア異常（約 60〜70 秒不通） | `mwifiex_pcie` の前後リロード（約 3〜5 秒で再接続） |
| Wi-Fi 省電力 / ASPM L1.2 | `on` / `1` | `off` / `0`（`scan-rand-mac = no`） |
| 内蔵マイク（`ALC298`） | `0x18` 誤検出・復帰後クリップノイズ | `alc298-surface.fw` + 復帰時 BIOS COEF 復元 |
| スピーカー EQ | 素のフラット ALSA 出力 | PipeWire ネイティブ L/R 独立 20 バンド EQ |
| メモリ圧縮 | ディスク swap または `lz4`（約 2.25:1） | `zstd` zRAM（実測約 3.4:1）+ KSM `smart_scan` |
| プリエンプション / I/O ブースト | `PREEMPT_LAZY`、`hwp_dynamic_boost = 0` | `preempt=full`、`hwp_dynamic_boost = 1` |
| ネットワーク | TCP `cubic` + ルーター平文 DNS | TCP `BBR` + `fq` + `tcp_fastopen = 3` + DoT DNS |
| 有効なシステムサービス | 49 個以上 | 37 個（失敗 0 件）、journal 上限 30M |
| 一晩スリープ消費 | 約 15〜30%（`s2idle`） | 約 0〜2%（30 分後 `suspend-then-hibernate`） |

詳細な比較データ：[日本語](./docs/BEFORE-AFTER-BENCHMARK.ja.md) | [English](./docs/BEFORE-AFTER-BENCHMARK.md) | [简体中文](./docs/BEFORE-AFTER-BENCHMARK.zh-CN.md)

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

## インストール

### 準備

- Ubuntu 24.04 LTS または Ubuntu 26.04 LTS（GNOME Wayland）
- 公式手順に沿って [`linux-surface`](https://github.com/linux-surface/linux-surface/wiki/Installation-and-Setup) カーネルおよび `iptsd` を導入済みであること
- 休止状態を使う場合のみ、Surface UEFI で Secure Boot を無効化しておくこと

### 手順 1：ダウンロードとインストール実行

端末を開き、**通常のデスクトップユーザー**のまま以下を実行します（`sudo ./install.sh` とは実行しないでください。必要な箇所でパスワード入力を求められます）：

```bash
sudo apt update && sudo apt install -y git
git clone https://github.com/1548san/surface-pro-4-ubuntu-tuning.git
cd surface-pro-4-ubuntu-tuning
./install.sh
```

8 つのモジュールを順に確認します。Enter で導入、`n` でスキップできます。標準モジュールを一括導入する場合は次を実行します：

```bash
./install.sh --all
```

不足パッケージ（`systemd-zram-generator`・`intel-media-va-driver-non-free`）の補完、PipeWire スピーカー EQ の既定出力切替、および GNOME 46〜50 拡張の有効化は自動で処理されます。

### 手順 2：再起動と動作確認

```bash
sudo reboot
```

再起動後、次のコマンドで主要項目が有効になっているか確認できます：

```bash
zramctl                                           # zstd zRAM の有効確認
wpctl status | grep -A 5 "Sinks:"                 # Surface Pro 4 Speaker EQ が既定出力か確認
iw dev $(nmcli -t -f DEVICE,TYPE dev | awk -F: '$2=="wifi"{print $1;exit}') get power_save
```

### 任意オプション

デフォルトでは無効です。必要な場合のみ `./install.sh` に追加してください：

- `--setup-hibernate`：4.5 GB のゼロ埋め `/swap.img` を作成し、30 分後 `suspend-then-hibernate` を設定します（`dracut` / `initramfs-tools` 自動判別）。
- `--enable-mitigations-off`：GRUB に `mitigations=off` を追加します（第 6 世代 Skylake の緩和策オーバーヘッドを削減しますが、サイドチャネル分離は低下します）。
- `--disable-auto-updates`：APT の自動更新を無効化し、`snap refresh --hold=forever` を設定します。

### アンインストール

```bash
./uninstall.sh
sudo reboot
```

## ディレクトリ構成

```text
.
├── install.sh                 # モジュール式インストーラー
├── uninstall.sh               # ロールバックスクリプト
├── wifi/                      # Marvell 88W8897 NetworkManager・modprobe・udev・スリープフック
├── audio/                     # ALC298 パッチ・COEF 保存復元スクリプト・PipeWire 20 バンド EQ
├── touch/                     # iptsd 設定・生 IPTS 無効化ルール
├── power/                     # 電源ボタン制御、3 段階 RAPL/GPU/C-state 制御、休止設定
├── system/                    # zRAM、KSM、sysctl、BBR、DoT DNS、i915、NVMe、Chrome ポリシー
├── screenshot/                # uinput による Dock 標準スクリーンショット起動
├── gnome-extensions/          # anim-speed、sysmon-desktop（CPU/W/RAM）、osk-toggle、osk-no-autocap
└── docs/                      # 日・英・中の比較レポートおよびスピーカー EQ ガイド
```

## ライセンス

[MIT License](./LICENSE)

*Surface*、*Windows*、*Dolby* は各社の登録商標です。本リポジトリには独自スクリプト、設定ファイル、および数値 EQ パラメータのみが含まれます。
