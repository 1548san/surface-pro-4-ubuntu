# Surface Pro 4 Ubuntu 高速化・タッチ操作最適化

[English](./README.md) | [简体中文](./README.zh-CN.md) | 日本語

**Microsoft Surface Pro 4** 上の **Ubuntu（GNOME Wayland + `linux-surface`）** の動作速度とタブレット操作性を改善し、Wi-Fi・マイク不具合やスピーカー音響補正もまとめて対処する最適化セットです。中核の高速化・低メモリ対策・タッチ操作改善は、近い構成の他の 4 GB タッチタブレットでも利用できます。

**Surface Pro 4（Core m3-6Y30、4 GB RAM、128 GB NVMe、Ubuntu 26.04 LTS、GNOME 50 Wayland、`linux-surface` 7.3）** にて開発・検証済み。**Ubuntu 24.04 LTS（GNOME 46）** および **i5 / i7** モデルに対応するほか、低メモリ対策・GNOME タブレット操作改善・ネットワーク・常駐削減モジュールは**他の 4 GB RAM Ubuntu タッチタブレット／2-in-1 端末**にもそのまま活用できます（[他の 4 GB タッチタブレットでの利用](#他の-4-gb-タッチタブレットでの利用)を参照）。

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
git clone https://github.com/1548san/surface-pro-4-ubuntu.git
cd surface-pro-4-ubuntu

# モジュールごとに選択して導入（Enter で導入、n でスキップ）
./install.sh

# またはリファレンス構成を一括導入
./install.sh --full
```

完了後に 1 回再起動します：

```bash
sudo reboot
```

主なオプション：

- `./install.sh --all`：標準モジュール（1〜7）を対話なしで一括導入（スワップ・CPU 緩和策・自動更新は変更しません）。
- `./install.sh --full`：リファレンス構成を一括適用（`--all` + `--setup-hibernate` + `--enable-mitigations-off` + `--disable-auto-updates`）。
- 個別オプション：
  - `--setup-hibernate`：4.5 GB のゼロ埋め `/swap.img` を作成し、30 分後 `suspend-then-hibernate` を有効化（`dracut` / `initramfs-tools` 自動判別）。
  - `--enable-mitigations-off`：GRUB に `mitigations=off` を追加（第 6 世代 Skylake の緩和策オーバーヘッドを削減しますが、サイドチャネル分離は低下します）。
  - `--disable-auto-updates`：APT 自動更新を無効化し、`snap refresh --hold=forever` を設定。

不足パッケージ（`systemd-zram-generator`・`intel-media-va-driver-non-free`）の補完、PipeWire 既定スピーカー EQ 切替、Dock スクリーンショット用 sudoers 設定、および GNOME 46〜50 拡張の有効化は自動で行われます。

### 方法 B：AI エージェントで自動再現

Surface Pro 4 上でローカル AI エージェント（Antigravity、Claude Code、Codex CLI、Gemini CLI、Cursor など）を利用している場合は、専用プロンプトをそのまま貼り付けるだけで機種差分の確認から導入・全項目検証まで自動で完了します。

コピー用プロンプト：
[AI Agent 1:1 再現ガイド（日本語）](./docs/AI-AGENT-PROMPT.ja.md) | [English](./docs/AI-AGENT-PROMPT.md) | [简体中文](./docs/AI-AGENT-PROMPT.zh-CN.md)

### 再起動後の確認

```bash
zramctl                                           # zstd zRAM の有効確認
wpctl status | grep speaker_eq_sink               # * が付いていれば既定出力として有効
iw dev $(nmcli -t -f DEVICE,TYPE dev | awk -F: '$2=="wifi"{print $1;exit}') get power_save
```

### アンインストール

標準の Ubuntu 設定へ戻す場合：

```bash
./uninstall.sh
sudo reboot
```

## 他の 4 GB タッチタブレットでの利用

本リポジトリの**低メモリ対策、GNOME タブレット操作改善、ネットワーク最適化、常駐サービス整理**は Surface Pro 4 固有ではないため、他の 4 GB RAM Ubuntu（GNOME Wayland）タッチタブレットや 2-in-1 端末（Surface Go、Surface Pro 3/5/6/7、Lenovo Miix / ThinkPad X1 Tablet、Dell Latitude 2-in-1 など）でも対話モード（`./install.sh`）で汎用モジュールのみ選択して利用できます：

| モジュール | 対象範囲 | 他機種（4 GB タブレット） | 補足 |
| :--- | :--- | :--- | :--- |
| **5/8 システム・低メモリ・通信** | 汎用 | **導入推奨（`Y`）** | `zstd` zRAM、KSM、低メモリ `sysctl`、`preempt=full`、TCP BBR、DoT DNS、NVMe 調整、Chrome Wayland／省メモリ設定。（`i915-surface.conf` は Intel GPU 専用だが他 GPU 環境でも無害。） |
| **6/8 GNOME タブレット UX・拡張** | 汎用 | **導入推奨（`Y`）** | `0.6x` アニメーション、デスクトップ CPU/W/RAM カード、トップバー OSK 切替、OSK 自動大文字無効、HiDPI 設定、Dock 標準スクリーンショット起動。 |
| **7/8 不要サービスの整理** | 汎用 | **導入推奨（`Y`）** | クラウド／VM／バックグラウンド索引サービスを停止し journal を 30M に制限。一般的な Ubuntu 環境でそのまま利用可能。 |
| **8/8 `suspend-then-hibernate`** | 汎用（4 GB RAM） | **任意（`Y`）** | Secure Boot 無効の 4 GB 環境で利用可能（4 GB 超の端末は `/swap.img` 容量を増やすこと）。 |
| **4/8 電源ボタン・自動電力制御** | Intel 端末向け | **任意（TDP 確認）** | `auto-power-profile.sh` は Intel `intel_pstate` / `intel-rapl:0` / Intel GPU 向け。CPU の TDP に応じて `PL1`/`PL2` を見直してください。電源ボタンスクリプトは汎用 `Power Button` へ自動フォールバックします。 |
| **1/8 Wi-Fi（`mwifiex_pcie`）** | Marvell 88W8897 専用 | **スキップ（`n`）** | Marvell `11ab:2b38` 搭載機（Surface Pro 4/5/6、Surface Book 1/2）専用。Intel / Realtek / Qualcomm Wi-Fi では不要。 |
| **2/8 音声（`ALC298` + EQ）** | Surface Pro 4 専用 | **スキップ（`n`）** | ピンパッチ（`10EC:108A`）、COEF 復元、スピーカー EQ 曲線は Surface Pro 4 筐体専用のため他機種ではスキップしてください。 |
| **3/8 タッチスクリーン（`iptsd`）** | Surface IPTS 専用 | **スキップ（`n`）** | `iptsd` を使う Surface 端末専用。標準 HID/I2C タッチパネル端末では不要です。 |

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
