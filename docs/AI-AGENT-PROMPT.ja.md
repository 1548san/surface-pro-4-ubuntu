# AI Agent 1:1 再現ガイド

[English](./AI-AGENT-PROMPT.md) | [简体中文](./AI-AGENT-PROMPT.zh-CN.md) | 日本語

Surface Pro 4（Ubuntu）上でローカル AI エージェント（Antigravity、Claude Code、Codex CLI、Gemini CLI、Cursor など）を利用している場合、以下のプロンプトをそのまま貼り付けるだけで、機種ごとの差異確認から全モジュール導入・最終検証まで自動で 100% 再現できます。

## コピー用プロンプト

```text
この Ubuntu（GNOME Wayland）上の Microsoft Surface Pro 4 を、https://github.com/1548san/surface-pro-4-ubuntu-tuning のリファレンス構成と 100% 同じ状態にセットアップしてください。

以下の手順に沿って進めてください：

1. 先に実機のハードウェア環境を確認（ハードコード厳禁）：
   - Ubuntu バージョン、カーネル（`uname -r`）、CPU、メモリ容量、Secure Boot / lockdown 状態（`/sys/kernel/security/lockdown`）を確認。
   - `linux-surface` カーネルと `iptsd` が未導入なら、先に https://github.com/linux-surface/linux-surface/wiki/Installation-and-Setup に従って導入し、`linux-surface` カーネルで再起動してから続行するよう案内する。
   - Marvell 88W8897 Wi-Fi（`11ab:2b38`）の PCI スロット、IPTS タッチスクリーン名、PipeWire/ALSA の物理スピーカーノード名（`pw-dump`）を確認。

2. リポジトリ取得とインストール実行：
   - `https://github.com/1548san/surface-pro-4-ubuntu-tuning.git` をクローン。
   - 通常のデスクトップユーザー権限で `./install.sh --full` を実行（`sudo ./install.sh` は使わない）し、リファレンス構成を 1:1 で導入する：
     - Wi-Fi 修正（省電力無効、ASPM L1.2 無効、`scan-rand-mac = no`、スリープ前後リロード）
     - Realtek ALC298 誤検出パッチ、復帰時 BIOS COEF 復元、PipeWire ネイティブ左右独立 20 バンドスピーカー EQ（`10-speaker-eq.conf`）
     - タッチスクリーン `iptsd` 調整および生 IPTS 無効化ルール
     - 電源ボタン制御（短押しロック・1 秒以上長押しでシャットダウンメニュー）と AC/バッテリー 3 段階自動制御（RAPL PL1/PL2、CPU ガバナー/EPP/最低周波数/C8-C10、Intel GPU 最低周波数/PM、PCIe ASPM、HWP ブースト）
     - 4 GB メモリ対策（`zstd` zRAM、低メモリ向け sysctl、KSM `smart_scan` + `MemoryKSM=yes`）、TCP BBR + DoT DNS、`i915` FBC/HuC、NVMe `read_ahead_kb=256`、`preempt=full`、Chrome Wayland タッチ/VA-API + メモリセーバー
     - GNOME 拡張（0.6x アニメーション速度、0.5 秒 CPU/W/RAM ウィジェット、OSK 切替、自動大文字無効）、HiDPI スケーリング、Dock 標準スクリーンショット起動
     - 不要なシステム／ユーザー常駐サービス整理と journal 30M 上限
     - `--full` に含まれる追加項目：4.5 GB `/swap.img` + 30 分後 `suspend-then-hibernate`（Secure Boot 無効時のみ）、`mitigations=off`、自動更新停止。（これらを無効にしたくない場合は、事前に確認するか `./install.sh --all` を使用する。）

3. 機種差分の調整：
   - 物理スピーカーノード名が `alsa_output.pci-0000_00_1f.3.analog-stereo` と異なる場合、`~/.config/pipewire/pipewire.conf.d/10-speaker-eq.conf` の `target.object` を修正して PipeWire を再起動し、物理出力 100%・既定出力 `speaker_eq_sink` に設定。
   - 既定マイク入力が内蔵マイク（`analog-input-internal-mic`）であることを確認。
   - `/etc/fstab` のルートパーティションに `noatime` が無ければ安全に追加し、`fstrim.timer` の有効化を確認。
   - Plundervolt マイクロコードでロック済みの `MSR 0x150` 低電圧化は試みない。

4. 全項目の動作確認と結果レポート出力：
   - `systemctl --failed` が 0 件であること
   - `iw dev <wifi> get power_save` が `off`、`l1_2_aspm` が `0` であること
   - `wpctl status` で `Surface Pro 4 Speaker EQ` が既定出力（`*`）かつ内蔵マイク有効であること
   - `zramctl` で `zstd` 有効、`/sys/kernel/mm/ksm/run` が `1` であること
   - `sysctl net.ipv4.tcp_congestion_control` が `bbr` であること
   - 現在の AC / バッテリー設定が `/usr/local/sbin/auto-power-profile.sh` と一致していること
   - 4 つの GNOME 拡張が `enabled-extensions` に登録済みであること
   - 休止状態を設定した場合、`/etc/default/grub.d/99-hibernate.cfg` の `resume=` と `resume_offset=` が `findmnt -no UUID /` および `filefrag -v /swap.img` と一致していること。

5. 完了後、カーネル引数・音声パッチ・initramfs/dracut・GNOME 拡張を反映するため 1 回再起動するよう案内してください。
```

## 補足

- CPU 緩和策や自動更新・既存スワップをそのまま残したい場合は、プロンプト内の `--full` を `--all` に変更してください。
- 標準状態へ戻す場合は `./uninstall.sh` 実行後に再起動します。
