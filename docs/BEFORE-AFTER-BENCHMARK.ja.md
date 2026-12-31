# Surface Pro 4（Ubuntu 26.04）最適化前後の比較レポート

[English](./BEFORE-AFTER-BENCHMARK.md) | [简体中文](./BEFORE-AFTER-BENCHMARK.zh-CN.md) | 日本語

実機検証環境：**Microsoft Surface Pro 4**（`Intel Core m3-6Y30` 4.5W ファンレス、`4 GB` オンボード LPDDR3 / 実効 `3.8 GiB`、`128 GB` NVMe SSD、`Marvell 88W8897` Wi-Fi、`Realtek ALC298` オーディオ、`Ubuntu 26.04 LTS` GNOME 50 Wayland、`linux-surface` 7.3）。

---

## 1. 主要ハードウェア・システム指標：標準 Ubuntu vs 最適化後

| 項目 | 標準 Ubuntu（初期状態） | 本スイート最適化後 | 体感・実運用での変化 |
| :--- | :--- | :--- | :--- |
| **スリープ復帰後の Wi-Fi（`mwifiex_pcie`）** | ファームウェア異常（`Timeout cmd id = 0x10`）で **約 60〜70 秒** 通信不能 | スリープ前後で安全リロード、**約 3〜5 秒** で自動再接続 | スリープ後の Wi-Fi フリーズを完全解消 |
| **Wi-Fi 省電力 & PCIe ASPM L1.2** | `Power save: on`、`l1_2_aspm = 1`、スキャン時ランダム MAC 有効 | `Power save: off`、`l1_2_aspm = 0`、`scan-rand-mac = no` | 遅延が安定し、突然の切断を防止 |
| **内蔵マイク（`ALC298`）** | 3.5mm 誤検出（`0x18`）による切替＆復帰後 ADC 飽和（`±32768`） | `alc298-surface.fw` による修正 + 復帰時 BIOS COEF 自動復元 | 再起動・スリープ復帰後もクリアにステレオ集音 |
| **スピーカー音質** | ALSA 素のフラット出力（小さくスカスカ） | PipeWire ネイティブ **20 バンド独立 L/R EQ**（`-4.5 dB` + `65 Hz` HPF） | Windows 相当の厚みと明瞭感、追加常駐メモリ **0 MB** |
| **CPU プリエンプション & I/O ブースト** | `PREEMPT_LAZY`、`hwp_dynamic_boost = 0`、AC 時も `powersave` | **`preempt = full`**、**`hwp_dynamic_boost = 1`**、AC 時 `performance` | タッチ操作・スクロール・アプリ起動が大幅に軽快化 |
| **AC 充電時の電力制限（RAPL）** | `PL1 = 15 W`（28 秒）、`PL2 = 15 W` | **`PL1 = 22 W`（56 秒）**、**`PL2 = 25 W`**（`PROCHOT` + `thermald` 保護） | AC 時に電力制限に当たらず最大ターボを持続 |
| **バッテリー時の電力制限（RAPL）** | バッテリー駆動でも `15 W / 15 W` まで上昇 | バランス：**`6 W / 15 W`**（`balance_performance`）、20% 未満：**`4.5 W / 8 W`** | Race-to-Idle でキビキビ動きつつ発熱・消費を抑制 |
| **CPU 最低下限 & ディープアイドル（AC）** | `min_perf_pct = 18%`、`C8/C9/C10` 有効（復帰遅延最大 **890 µs**） | AC：**`min_perf_pct = 60%`**、**`C8/C9/C10` 無効**（バッテリー時は自動復帰） | 入力や描画の微細な引っかかりを解消 |
| **Intel HD 515 GPU（AC）** | アイドル時 `300 MHz` へ低下 + ランタイム省電力（`auto`） | AC：**下限 `850 MHz`**（最大 850 MHz）+ PM **`on`**（バッテリー時は `300 MHz/auto`） | 60 fps 描画やウィンドウ遷移の立ち上がり遅延ゼロ |
| **PCIe ASPM ポリシー** | `default` | AC：**`performance`**（バッテリー時は **`powersave`**、Marvell L1.2 は無効維持） | NVMe / GPU / Wi-Fi のリンク復帰遅延を削減 |
| **4 GB メモリ圧縮（zRAM + KSM）** | ディスクスワップ中心（または `lz4` 約 2.25:1） | **`zstd` zRAM 5.6 GB**（実測 **約 3.4:1** 圧縮）+ **KSM `smart_scan`** | 4 GB でも Electron/ブラウザ併用が 6〜7 GB 相当の余裕に |
| **VFS & NVMe キャッシュ** | `vfs_cache_pressure = 100`、`read_ahead_kb = 128` | **`vfs_cache_pressure = 50`**、**`read_ahead_kb = 256`**、`noatime` | アプリ再起動やファイル読み込みが高速化 |
| **ネットワーク** | TCP `cubic` + `fq_codel` + 平文ルーター DNS | **TCP `BBR` + `fq` + `tcp_fastopen = 3` + `tcp_slow_start_after_idle = 0` + DoT 暗号化 DNS（`1.1.1.1` / `8.8.8.8`）** | Web ページ初期表示の高速化と Wi-Fi 安定性向上 |
| **バックグラウンドサービス** | 49 個以上の自動起動サービス（cloud-init / bolt / apport 等） | **37 個の必須サービス**に削減、**エラー 0 件**、ログ上限 `30M` | アイドル消費削減＆日中の急な更新フリーズを防止 |
| **一晩スリープ消費電力** | `s2idle` で一晩 **約 15〜30%** 減少 | **`suspend-then-hibernate`**（30 分後自動で 4.5 GB 休止状態へ移行） | 一晩放置のバッテリー消費を **約 0〜2%** まで低減 |
| **デスクトップ UI & タブレット補助** | 標準 `1.0x` アニメーション、標準 Dock | **`0.6x` 高速アニメーション**、Dock 不透明度 `0.86`、1 タップ標準スクショ、0.5 秒 CPU/電力(W)/メモリウィジェット | タブレットとして直感的に使える軽快な UI |

---

## 2. 総合パフォーマンス＆体感改善の推定まとめ

| 項目 | AC 充電中（最大性能） | バッテリー駆動（バランス） | 主な寄与 |
| :--- | :---: | :---: | :--- |
| **CPU 演算・持続パフォーマンス** | **+15% ～ +25%** | **+10% ～ +18%** | `mitigations=off`（任意）+ AC 時 `22W/25W`・56 秒ウィンドウ |
| **タッチ・スクロール・UI 応答性** | **+40% ～ +60%** | **+25% ～ +35%** | `preempt=full` + GPU `850 MHz` + `C8–C10` 無効 + `0.6x` アニメーション |
| **アプリ起動（コールド / ウォーム）** | **+25% ～ +40%** | **+15% ～ +25%** | `hwp_dynamic_boost=1` + AC `performance` + `vfs_cache_pressure=50` |
| **4 GB マルチタスク耐性** | **+60% ～ +100%** | **+60% ～ +100%** | `zstd` zRAM（3.4:1）+ KSM + MGLRU + Chrome 省メモリ |
| **1080p 動画再生時 CPU 負荷** | **-40% ～ -60%** | **-40% ～ -60%** | Intel `iHD` + `i915` FBC/HuC + Chrome Wayland ゼロコピー VA-API |
| **一晩スリープ消費電力** | — | **-70% ～ -90%** | 30 分後自動 `suspend-then-hibernate` |

> 実機計測：AC 最大性能設定（`PL1 = 22W`、`GPU = 850 MHz`、`min_perf_pct = 60%`）での軽負荷時 CPU パッケージ温度は **37〜39°C** と非常に低温・安定しています。
