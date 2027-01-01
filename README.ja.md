# Surface Pro 4 Ubuntu 性能・タブレット体験最適化

[English](./README.md) | [简体中文](./README.zh-CN.md) | 日本語

**Microsoft Surface Pro 4（Ubuntu GNOME Wayland + `linux-surface`）** 向けの性能チューニング、タッチ操作改善、およびハードウェア不具合修正セットです。スリープ復帰後の Wi-Fi 断絶、内蔵マイク異常、スピーカー音質、待機電力消費、および 4 GB 低メモリ環境のボトルネックをまとめて解消します。

**Surface Pro 4（Core m3-6Y30 / 4 GB RAM / Ubuntu 26.04 LTS）** にて検証済みで、**Ubuntu 24.04 LTS** および **i5 / i7** モデルに対応します。低メモリ対策、スケジューリング、ネットワーク、GNOME タブレット操作モジュールは**近い構成の他の 4 GB Ubuntu タッチタブレット**でも利用できます。

## 最適化効果

4 GB RAM 搭載 Surface Pro 4 と標準 Ubuntu の比較結果：

| 分野 | 実測 / 改善目安 | 概要 |
| :--- | :--- | :--- |
| **タッチ・UI 応答性** | **+40% ～ +60%** | スクロール・画面遷移・タッチ追従性を改善し、AC 接続時の微細な引っかかりを解消 |
| **アプリ起動速度** | **+25% ～ +40%** | コールド／ウォーム起動の遅延を短縮し、頻用アプリの再起動を高速化 |
| **4 GB メモリ多重作業** | **+60% ～ +100%** | 高圧縮 zRAM・KSM ページ統合・常駐削減により複数タブ併用時の余裕を確保 |
| **AC 接続時の持続性能** | **+15% ～ +25%** | AC 時に電力上限を解放し高性能プロファイルへ切替、バッテリー時は自動で省電力・低温制御 |
| **1080p 動画デコード** | **CPU 負荷 40% ～ 60% 削減** | Intel GPU ハードウェア再生を有効化し、再生時の発熱と消費電力を低減 |
| **一晩スリープ待機** | **待機消費 70% ～ 90% 削減** | 閉じて 30 分後に休止状態へ自動移行し、一晩消費を約 15–30% から約 0–2% へ抑制 |
| **スリープ復帰後 Wi-Fi** | **60–70 秒不通 → 3–5 秒復帰** | 省電力と ASPM L1.2 を無効化しスリープ前後でドライバを安全再読込 |
| **マイク・スピーカー** | **マイク復旧 / 音質改善** | 内蔵マイク認識と復帰ノイズを修正し、PipeWire 標準の 20 バンド EQ で音響補正 |
| **タブレット補助機能** | **ネイティブ統合** | 電源短押しロック／長押し電源メニュー、トップバー OSK 切替、Dock スクショ、監視ウィジェット |

詳細パラメータ・比較レポート：[日本語](./docs/BEFORE-AFTER-BENCHMARK.ja.md) | [English](./docs/BEFORE-AFTER-BENCHMARK.md) | [简体中文](./docs/BEFORE-AFTER-BENCHMARK.zh-CN.md)

## インストール

### 前提条件

- Ubuntu 24.04 LTS または Ubuntu 26.04 LTS（GNOME Wayland）
- Surface Pro 4 では公式手順に沿って [`linux-surface`](https://github.com/linux-surface/linux-surface/wiki/Installation-and-Setup) カーネルと `iptsd` を導入済みであること（他社タブレットでは不要）
- 休止状態を有効化する場合は UEFI で Secure Boot を無効化

### 方法 A：端末からインストール

**通常のデスクトップユーザー**で以下を実行します（`sudo ./install.sh` とは実行しないでください。特権が必要な箇所で認証を求められます）：

```bash
sudo apt update && sudo apt install -y git
git clone https://github.com/1548san/surface-pro-4-ubuntu.git
cd surface-pro-4-ubuntu
./install.sh
```

対話モードでは 8 モジュールを順に選択します（`Enter` で導入、`n` でスキップ）。非対話プリセット：

- `./install.sh --all`：標準モジュール（1〜7）を一括導入（スワップ・CPU 緩和策・自動更新設定は変更しません）
- `./install.sh --full`：フルリファレンス構成を適用（30 分後休止状態・`mitigations=off`・自動更新停止を含む）

導入後、再起動して反映します：

```bash
sudo reboot
```

不足パッケージ、PipeWire 既定 EQ 出力、Dock スクリーンショット権限、および GNOME 46〜50 拡張は自動で設定されます。

### 方法 B：AI エージェントによる自動セットアップ

ローカル AI エージェント（Antigravity、Claude Code、Codex CLI、Gemini CLI、Cursor など）を利用している場合、以下ガイドのプロンプトを貼り付けることでハードウェア確認・導入・検証を自動化できます：

[AI Agent 自動セットアップガイド（日本語）](./docs/AI-AGENT-PROMPT.ja.md) | [English](./docs/AI-AGENT-PROMPT.md) | [简体中文](./docs/AI-AGENT-PROMPT.zh-CN.md)

### 動作確認

再起動後、主要コンポーネントの状態を確認できます：

```bash
zramctl                                           # zstd zRAM の有効確認
wpctl status | grep speaker_eq_sink               # * が付いていれば既定出力として有効
iw dev $(nmcli -t -f DEVICE,TYPE dev | awk -F: '$2=="wifi"{print $1;exit}') get power_save
```

### アンインストール

ロールバックスクリプトを実行して再起動すると、標準 Ubuntu の設定へ復元されます：

```bash
./uninstall.sh
sudo reboot
```

## 他の 4 GB タブレットでの互換性

低メモリ対策、スケジューリング、ネットワーク、および GNOME タブレット操作モジュールは機種非依存のため、他の 4 GB RAM Ubuntu タッチタブレット・2-in-1 端末（Surface Go、Surface Pro 3/5/6/7、Lenovo Miix、ThinkPad X1 Tablet、Dell Latitude 2-in-1 等）でも利用可能です。

Surface Pro 4 以外の機種では対話モード（`./install.sh`）で下表のとおり選択してください：

| モジュール | 適用範囲 | 他機種（4 GB タブレット） | 概要 |
| :--- | :--- | :--- | :--- |
| **5/8 システム・低メモリ・通信** | 汎用 | **推奨（`Y`）** | `zstd` zRAM、KSM 重複排除、低メモリ `sysctl`、`preempt=full`、TCP BBR、DoT DNS、Chrome 省メモリ・VA-API |
| **6/8 GNOME・タブレット UX** | 汎用 | **推奨（`Y`）** | アニメーション高速化、監視ウィジェット、トップバー OSK 切替、自動大文字無効、HiDPI、Dock スクショ |
| **7/8 不要バックグラウンド整理** | 汎用 | **推奨（`Y`）** | 不要なクラウド・VM・検索インデックスサービスを停止しログ容量を制限 |
| **8/8 `suspend-then-hibernate`** | 汎用（4 GB） | **任意（`Y`）** | Secure Boot 無効環境向け。4 GB 超の端末では `/swap.img` 容量を調整してください |
| **4/8 電源ボタン・自動電力制御** | Intel 端末向け | **任意（TDP 確認）** | 電源ボタン制御は汎用 `Power Button` 対応。3 段階制御は Intel CPU/GPU 向けのため TDP に応じて `PL1`/`PL2` を確認 |
| **1/8 Wi-Fi（`mwifiex_pcie`）** | Marvell 88W8897 | **スキップ（`n`）** | Marvell `11ab:2b38`（Surface Pro 4/5/6、Book 1/2）専用。Intel / Realtek / Qualcomm 無線では不要 |
| **2/8 音声（`ALC298` + EQ）** | Surface Pro 4 専用 | **スキップ（`n`）** | ピンパッチ、COEF 復元、スピーカー EQ 曲線は Surface Pro 4 固有設計 |
| **3/8 タッチパネル（`iptsd`）** | Surface IPTS 専用 | **スキップ（`n`）** | `iptsd` 採用 Surface 専用。標準 HID/I2C タッチパネルでは不要 |

## 技術詳細

### 任意フラグ

- `--setup-hibernate`：4.5 GB ゼロ埋め `/swap.img` を作成し、30 分後 `suspend-then-hibernate` を構成（`dracut` / `initramfs-tools` 自動判別）
- `--enable-mitigations-off`：GRUB に `mitigations=off` を追加（第 6 世代 Skylake の緩和策オーバーヘッド削減／サイドチャネル分離は低下）
- `--disable-auto-updates`：APT 自動更新を無効化し、`snap refresh --hold=forever` を設定

### 3 段階自動電源・ハードウェア制御

`power/auto-power-profile.sh` は `udev`（AC 着脱）、60 秒間隔の `systemd` タイマー、および `systemd-sleep` 復帰フックから実行されます：

| パラメータ | AC 接続時 | バッテリー（>= 20%） | バッテリー（< 20%） |
| :--- | :--- | :--- | :--- |
| `powerprofilesctl` | `performance` | `balanced` | `power-saver` |
| CPU ガバナー / EPP | `performance` / `performance` | `powersave` / `balance_performance` | `powersave` / `balance_power` |
| `intel_pstate/min_perf_pct` | `60` | `18` | `18` |
| `C8 / C9 / C10` アイドル状態 | 無効 | 有効 | 有効 |
| RAPL `PL1`（時間窓） | `22 W`（`56 s`） | `6 W`（`28 s`） | `4.5 W`（`28 s`） |
| RAPL `PL2` | `25 W` | `15 W` | `8 W` |
| Intel GPU `gt_min_freq_mhz` / PM | `850 MHz` / `on` | `300 MHz` / `auto` | `300 MHz` / `auto` |
| PCIe ASPM ポリシー | `performance` | `powersave` | `powersave` |

ハードウェアの `PROCHOT` 保護と `thermald` は常時有効です。Core m3-6Y30 の AC 軽負荷時 `x86_pkg_temp` は実測 37〜39°C です。

### スピーカー音響補正（PipeWire 標準機能）

`audio/10-speaker-eq.conf` は外部常駐ソフトを使用せず、PipeWire 標準の `libpipewire-module-filter-chain` のみで構成します：

- クリップ防止用 `-4.5 dB` プリアンプ（`0.5957`）
- 小型スピーカー保護用 `65 Hz`（`Q = 0.707`）ハイパスフィルタ
- `alsa_output.pci-0000_00_1f.3.analog-stereo` 向け左右独立 20 バンド EQ
- 3.5mm ヘッドホン自動バイパス（`audio/11-headphone-raw.conf` + `speaker-eq-autoswitch.service`）：ヘッドホン接続時は EQ なしのビット等倍パススルーへ自動切替、取り外し時はスピーカー EQ へ自動復帰し、個別音量記憶と統一された GNOME 音量 OSD を維持

構成詳細と手動設定手順：[日本語](./docs/SPEAKER-EQ-GUIDE.ja.md) | [English](./docs/SPEAKER-EQ-GUIDE.md) | [简体中文](./docs/SPEAKER-EQ-GUIDE.zh-CN.md)

### ディレクトリ構成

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
└── docs/                      # 三言語比較レポート、スピーカー EQ ガイド、AI Agent ガイド
```

## ライセンス

[MIT License](./LICENSE)

*Surface*、*Windows*、*Dolby* は各社の登録商標です。本リポジトリには独自スクリプト、設定ファイル、および数値 EQ パラメータのみが含まれます。
