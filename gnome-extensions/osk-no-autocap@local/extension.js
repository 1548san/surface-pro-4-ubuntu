import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';

export default class OskNoAutocapExtension extends Extension {
    _patchKeyboard(kb) {
        if (!kb)
            return;

        if (kb._surroundingTextId) {
            Main.inputMethod.disconnect(kb._surroundingTextId);
            kb._surroundingTextId = 0;
        }

        const proto = Object.getPrototypeOf(kb);
        if (!this._keyboardProto && proto && typeof proto._updateLevelFromHints === 'function') {
            this._keyboardProto = proto;
            this._origUpdateLevelFromHints = proto._updateLevelFromHints;

            proto._updateLevelFromHints = function (userInputHappened) {
                if (this._latched)
                    return;

                if (userInputHappened && this._currentPage === this._layers['shift'])
                    this._setActiveLevel('default');
            };
        }

        if (!kb._latched && kb._layers?.['default'])
            kb._setActiveLevel('default');
    }

    enable() {
        this._origUpdateLevelFromHints = null;
        this._keyboardProto = null;
        this._origSyncEnabled = null;

        const mgr = Main.keyboard;
        if (!mgr)
            return;

        if (mgr._keyboard) {
            this._patchKeyboard(mgr._keyboard);
        } else if (typeof mgr._syncEnabled === 'function') {
            this._origSyncEnabled = mgr._syncEnabled;
            const self = this;
            mgr._syncEnabled = function (...args) {
                const res = self._origSyncEnabled.apply(this, args);
                if (this._keyboard)
                    self._patchKeyboard(this._keyboard);
                return res;
            };
        }
    }

    disable() {
        if (this._origSyncEnabled && Main.keyboard) {
            Main.keyboard._syncEnabled = this._origSyncEnabled;
        }
        if (this._keyboardProto && this._origUpdateLevelFromHints) {
            this._keyboardProto._updateLevelFromHints = this._origUpdateLevelFromHints;
        }
        this._origSyncEnabled = null;
        this._keyboardProto = null;
        this._origUpdateLevelFromHints = null;
    }
}
