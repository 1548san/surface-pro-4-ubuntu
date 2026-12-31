import Clutter from 'gi://Clutter';
import St from 'gi://St';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';

export default class OskToggleExtension extends Extension {
    enable() {
        this._button = new PanelMenu.Button(0.0, 'OSK Quick Toggle', true);
        this._button.can_focus = false;

        const icon = new St.Icon({
            icon_name: 'input-keyboard-symbolic',
            style_class: 'system-status-icon',
        });
        this._button.add_child(icon);

        const toggle = () => {
            if (Main.keyboard.visible) {
                Main.keyboard.close();
            } else {
                Main.keyboard.open(Main.layoutManager.primaryIndex);
            }
        };

        if (typeof Clutter.ClickGesture === 'function') {
            const clickGesture = new Clutter.ClickGesture();
            clickGesture.connect('recognize', toggle);
            this._button.add_action(clickGesture);
        } else {
            this._button.connect('button-press-event', () => {
                toggle();
                return Clutter.EVENT_STOP;
            });
            this._button.connect('touch-event', (_actor, event) => {
                if (event.type() === Clutter.EventType.TOUCH_BEGIN) {
                    toggle();
                    return Clutter.EVENT_STOP;
                }
                return Clutter.EVENT_PROPAGATE;
            });
        }

        Main.panel.addToStatusArea(this.uuid, this._button, 1, 'right');
    }

    disable() {
        this._button?.destroy();
        this._button = null;
    }
}
