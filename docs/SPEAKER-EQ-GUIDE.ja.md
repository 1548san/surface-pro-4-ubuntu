# Surface Pro 4 の Windows Dolby 相当スピーカー音質を Linux（PipeWire）で再現するガイド

[English](./SPEAKER-EQ-GUIDE.md) | [简体中文](./SPEAKER-EQ-GUIDE.zh-CN.md) | 日本語

## なぜ Linux では Surface Pro 4 のスピーカーがスカスカに聞こえるのか？

Surface Pro 4 は **Realtek ALC298** オーディオコーデック（`SUBSYS 10EC:108A`）で画面ベゼル内の小型フロントステレオスピーカーを駆動しています。

Windows 環境では、Surface Pro 4 筐体の音響特性に合わせて測定された **Dolby Audio（DAX2）** 補正が常時適用されており、低域補強（`141–328 Hz`）、筐体共振の抑制（`656 Hz`・`3 kHz`・`4.7 kHz`）、高域の明瞭化（`9–11.25 kHz`）に加え、左右の内部構造の非対称性に合わせた **L/R 独立 20 バンド補正**が行われています。

標準状態の Linux（ALSA / PipeWire）ではこれが一切適用されずフラットな信号がそのまま出力されるため、音量が小さく軽く聞こえてしまいます。

---

## EasyEffects ではなく PipeWire ネイティブ `filter-chain` を使う理由

**4 GB RAM** の Surface Pro 4 で EasyEffects を導入すると、100 個以上の Qt/KF6/LV2 パッケージ（約 350〜400 MB）が必要になり、バックグラウンドデーモンも常駐します。

一方、PipeWire 標準内蔵の **`libpipewire-module-filter-chain`** と組み込みフィルタ（`mixer`・`bq_highpass`・`bq_peaking`）を使えば：
- **追加パッケージ 0 個**
- **追加の常駐プロセス 0 個**
- **追加メモリ消費ほぼ 0 MB**
- PipeWire グラフ内で直接・低遅延で処理されます

---

## 信号処理チェーン構成（`audio/10-speaker-eq.conf`）

```text
[各アプリ] ──► speaker_eq_sink（仮想デフォルト出力、priority.session = 1500）
                 ├── 左チャンネル (FL):
                 │     preamp_l（-4.5 dB ヘッドルーム減衰、Gain = 0.5957）
                 │       ──► hp_l（65 Hz 低域保護ハイパス、Q = 0.707）
                 │       ──► 左独立 20 バンド bq_peaking EQ（47 Hz → 19688 Hz）
                 └── 右チャンネル (FR):
                       preamp_r（-4.5 dB ヘッドルーム減衰、Gain = 0.5957）
                         ──► hp_r（65 Hz 低域保護ハイパス、Q = 0.707）
                         ──► 右独立 20 バンド bq_peaking EQ（47 Hz → 19688 Hz）
                 ──► speaker_eq_output ──► alsa_output.pci-0000_00_1f.3.analog-stereo（音量 100%）
```

### 各ステージの役割
1. **プリアンプ `-4.5 dB`（`0.5957`）**：一部帯域で `+8 dB`〜`+10 dB` ブーストするため、デジタルクリッピングによる音割れを防止します。
2. **`65 Hz` ハイパスフィルタ（`bq_highpass`、`Q = 0.707`）**：小型スピーカーで再生できない超低域をカットし、大音量時のビビリ音を防ぎます。
3. **左右独立 20 バンド EQ**：左右筐体の音響差まで含めて精密に補正します（`4688 Hz`・`7125 Hz`・`9000 Hz`・`11250 Hz` など左右で異なる補正値を使用）。

---

## 導入および動作確認手順

```bash
# 1. PipeWire フィルタチェーン設定を配置
mkdir -p ~/.config/pipewire/pipewire.conf.d
cp audio/10-speaker-eq.conf ~/.config/pipewire/pipewire.conf.d/

# 2. 音割れ防止のため GNOME の 100% 超オーバーアンプリフィケーションを無効化
gsettings set org.gnome.desktop.sound allow-volume-above-100-percent false

# 3. PipeWire / WirePlumber を再起動
systemctl --user restart pipewire pipewire-pulse wireplumber
sleep 1.5

# 4. 適用状態を確認
wpctl status
```

`wpctl status` で以下を確認してください：
- `Filters` の下に `* <ID>. speaker_eq_sink [Audio/Sink]`（`*` がデフォルト出力）が表示されていること。
- `Sinks` の下の物理出力（`Built-in Audio Analog Stereo` 等）が `[vol: 1.00]` になっていること。
- 自動切替されない場合は一度だけ手動指定します（再起動後も記憶されます）：
  ```bash
  wpctl set-volume <物理シンクID> 1.0
  wpctl set-default <speaker_eq_sink_ID>
  ```

### ヘッドホン利用時のヒント
有線ヘッドホンを接続する際は、GNOME の「設定 → サウンド → 出力」から一時的に物理出力（`Built-in Audio Analog Stereo`）へ切り替えると、スピーカー専用 EQ を通さずフラットに聴けます。

### 3.5mm ヘッドホン自動バイパスと音量 OSD 統一
インストーラーは `audio/11-headphone-raw.conf`（PipeWire 標準 `copy` ノードによる無加工パススルー `headphone_raw_sink`）とイベント駆動のユーザーサービス `speaker-eq-autoswitch.service`（待機時 CPU 0%）も自動配置します：
- **3.5mm ヘッドホン接続時**：自動で `headphone_raw_sink` へ切り替わり、EQ なしの原音出力・独立した音量記憶・スピーカーと統一された GNOME 音量 OSD 表示を維持します。
- **3.5mm ヘッドホン抜去時**：自動で `speaker_eq_sink` へ復帰し、ハードウェア出力を 100% に保ちます。
- **Bluetooth / USB / HDMI 出力**：干渉せずそのまま動作します。
