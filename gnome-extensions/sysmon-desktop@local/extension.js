import Clutter from 'gi://Clutter';
import GLib from 'gi://GLib';
import St from 'gi://St';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';

const CARD_WIDTH = 248;
const BAR_MAX_WIDTH = 216;
const MARGIN_RIGHT = 22;
const MARGIN_TOP = 46;

export default class DesktopSysMonExtension extends Extension {
    enable() {
        this._decoder = new TextDecoder('utf-8');
        const lang = (GLib.get_language_names()[0] || 'en').toLowerCase();
        if (lang.startsWith('zh')) {
            this._labels = {title: '系统监控 · Surface Pro', mem: '内存', swap: 'zRAM / 交换'};
        } else if (lang.startsWith('ja')) {
            this._labels = {title: 'システム監視 · Surface Pro', mem: 'メモリ', swap: 'zRAM / Swap'};
        } else {
            this._labels = {title: 'System Monitor · Surface Pro', mem: 'RAM', swap: 'zRAM / Swap'};
        }

        this._prevTotal = 0;
        this._prevIdle = 0;
        this._prevEnergy = null;
        this._prevEnergyTime = 0;
        this._maxEnergyRange = Number(this._readText('/sys/class/powercap/intel-rapl:0/max_energy_range_uj').trim()) || 0;

        this._card = new St.BoxLayout({
            style_class: 'sysmon-card',
            vertical: true,
            reactive: false,
            can_focus: false,
        });

        const title = new St.Label({
            text: this._labels.title,
            style_class: 'sysmon-title',
        });
        this._card.add_child(title);

        // CPU row
        const cpuRow = new St.BoxLayout({style_class: 'sysmon-row'});
        cpuRow.add_child(new St.Label({text: 'CPU', style_class: 'sysmon-label', x_expand: true}));
        this._cpuVal = new St.Label({text: '0%', style_class: 'sysmon-value'});
        cpuRow.add_child(this._cpuVal);
        this._card.add_child(cpuRow);

        const cpuBarBg = new St.Widget({style_class: 'sysmon-bar-bg', width: BAR_MAX_WIDTH});
        this._cpuBarFill = new St.Widget({style_class: 'sysmon-bar-fill', width: 2});
        cpuBarBg.add_child(this._cpuBarFill);
        this._card.add_child(cpuBarBg);

        // Memory row
        const memRow = new St.BoxLayout({style_class: 'sysmon-row'});
        memRow.add_child(new St.Label({text: this._labels.mem, style_class: 'sysmon-label', x_expand: true}));
        this._memVal = new St.Label({text: '0%', style_class: 'sysmon-value'});
        memRow.add_child(this._memVal);
        this._card.add_child(memRow);

        const memBarBg = new St.Widget({style_class: 'sysmon-bar-bg', width: BAR_MAX_WIDTH});
        this._memBarFill = new St.Widget({style_class: 'sysmon-bar-fill', width: 2});
        memBarBg.add_child(this._memBarFill);
        this._card.add_child(memBarBg);

        // Swap / zRAM row
        this._swapLabel = new St.Label({text: `${this._labels.swap}: 0.0 GiB`, style_class: 'sysmon-sub'});
        this._card.add_child(this._swapLabel);

        Main.layoutManager._backgroundGroup.add_child(this._card);
        this._reposition();

        this._monitorsChangedId = Main.layoutManager.connect('monitors-changed', () => {
            this._reposition();
        });

        this._update();
        this._timerId = GLib.timeout_add(GLib.PRIORITY_LOW, 500, () => {
            this._update();
            return GLib.SOURCE_CONTINUE;
        });
    }

    _reposition() {
        const monitor = Main.layoutManager.primaryMonitor;
        if (!monitor || !this._card)
            return;
        this._card.set_position(
            monitor.x + monitor.width - CARD_WIDTH - MARGIN_RIGHT,
            monitor.y + MARGIN_TOP
        );
    }

    _barColor(pct) {
        if (pct >= 85)
            return '#ef5350';
        if (pct >= 65)
            return '#ffa726';
        return '#4fc3f7';
    }

    _readText(path) {
        try {
            const [ok, bytes] = GLib.file_get_contents(path);
            if (!ok)
                return '';
            return this._decoder.decode(bytes);
        } catch (_e) {
            return '';
        }
    }

    _update() {
        try {
            // 1. CPU 占用
            const statLine = this._readText('/proc/stat').split('\n')[0] || '';
            const parts = statLine.trim().split(/\s+/).slice(1).map(Number);
            if (parts.length >= 5) {
                const idle = parts[3] + (parts[4] || 0);
                const total = parts.reduce((a, b) => a + b, 0);
                let cpuPct = 0;
                if (this._prevTotal > 0 && total > this._prevTotal) {
                    const dTotal = total - this._prevTotal;
                    const dIdle = idle - this._prevIdle;
                    cpuPct = Math.max(0, Math.min(100, Math.round((1 - dIdle / dTotal) * 100)));
                }
                this._prevTotal = total;
                this._prevIdle = idle;

                // 读取 Intel RAPL 实时 CPU 封装功耗（W）
                let wattSuffix = '';
                try {
                    const nowUs = GLib.get_monotonic_time();
                    const energyStr = this._readText('/sys/class/powercap/intel-rapl:0/energy_uj').trim();
                    if (energyStr) {
                        const energyUj = Number(energyStr);
                        if (this._prevEnergy !== null && nowUs > this._prevEnergyTime) {
                            let dEnergy = energyUj - this._prevEnergy;
                            if (dEnergy < 0 && this._maxEnergyRange > 0)
                                dEnergy += this._maxEnergyRange;
                            const watts = dEnergy / (nowUs - this._prevEnergyTime);
                            if (watts >= 0 && watts < 100)
                                wattSuffix = ` · ${watts.toFixed(1)}W`;
                        }
                        this._prevEnergy = energyUj;
                        this._prevEnergyTime = nowUs;
                    }
                } catch (_e) {}

                this._cpuVal.set_text(`${cpuPct}%${wattSuffix}`);
                this._cpuBarFill.set_width(Math.max(2, Math.round((cpuPct / 100) * BAR_MAX_WIDTH)));
                this._cpuBarFill.set_style(`background-color: ${this._barColor(cpuPct)};`);
            }

            // 2. 内存与 Swap/zRAM 占用
            const memText = this._readText('/proc/meminfo');
            const mem = {};
            for (const line of memText.split('\n')) {
                const m = line.match(/^(\w+):\s+(\d+)/);
                if (m)
                    mem[m[1]] = Number(m[2]);
            }
            const totalKb = mem.MemTotal || 1;
            const availKb = mem.MemAvailable ?? mem.MemFree ?? 0;
            const usedKb = Math.max(0, totalKb - availKb);
            const memPct = Math.max(0, Math.min(100, Math.round((usedKb / totalKb) * 100)));

            this._memVal.set_text(`${memPct}%`);
            this._memBarFill.set_width(Math.max(2, Math.round((memPct / 100) * BAR_MAX_WIDTH)));
            this._memBarFill.set_style(`background-color: ${this._barColor(memPct)};`);

            const swapTotalKb = mem.SwapTotal || 0;
            const swapFreeKb = mem.SwapFree || 0;
            const swapUsedGib = (Math.max(0, swapTotalKb - swapFreeKb) / 1048576).toFixed(2);
            const swapTotalGib = (swapTotalKb / 1048576).toFixed(1);
            this._swapLabel.set_text(`${this._labels.swap}: ${swapUsedGib} / ${swapTotalGib} GiB`);
        } catch (_e) {
            // 忽略单次采样错误，保持桌面稳定
        }
    }

    disable() {
        if (this._timerId) {
            GLib.source_remove(this._timerId);
            this._timerId = null;
        }
        if (this._monitorsChangedId) {
            Main.layoutManager.disconnect(this._monitorsChangedId);
            this._monitorsChangedId = null;
        }
        this._card?.destroy();
        this._card = null;
    }
}
