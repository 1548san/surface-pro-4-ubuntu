import St from 'gi://St';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

export default class AnimSpeedExtension extends Extension {
    enable() {
        this._origFactor = St.Settings.get().slow_down_factor;
        St.Settings.get().slow_down_factor = 0.6;
    }

    disable() {
        St.Settings.get().slow_down_factor = this._origFactor ?? 1.0;
    }
}
