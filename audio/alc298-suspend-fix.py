#!/usr/bin/env python3
"""Save Realtek ALC298 BIOS-initialized HDA state at boot and restore it after suspend."""
import fcntl
import json
import os
import struct
import sys
import time

HWDEP_PATH = "/dev/snd/hwC0D0"
STATE_PATH = "/var/lib/alc298-boot-state.json"
HDA_IOCTL_VERB_WRITE = 0xC0084811
EXPECTED_VENDOR = 0x10EC0298
PIN_NIDS = [0x12, 0x13, 0x14, 0x17, 0x18, 0x19, 0x1A, 0x1D, 0x1E, 0x1F, 0x21]
NUM_COEFS = 150


def hda_verb(fd, nid, verb, param):
    if (verb & 0xFF) == 0 and (verb >> 8) in (0x2, 0x3, 0x4, 0x5, 0xA, 0xB, 0xC, 0xD):
        v = (nid << 24) | (verb << 8) | (param & 0xFFFF)
    else:
        v = (nid << 24) | (verb << 8) | (param & 0xFF)
    buf = bytearray(struct.pack("<II", v, 0))
    fcntl.ioctl(fd, HDA_IOCTL_VERB_WRITE, buf)
    return struct.unpack("<II", buf)[1]


def get_coef(fd, idx):
    hda_verb(fd, 0x20, 0x500, idx)
    return hda_verb(fd, 0x20, 0xC00, 0) & 0xFFFF


def set_coef(fd, idx, val):
    hda_verb(fd, 0x20, 0x500, idx)
    hda_verb(fd, 0x20, 0x400, val & 0xFFFF)


def set_pin_default(fd, nid, cfg):
    hda_verb(fd, nid, 0x71C, cfg & 0xFF)
    hda_verb(fd, nid, 0x71D, (cfg >> 8) & 0xFF)
    hda_verb(fd, nid, 0x71E, (cfg >> 16) & 0xFF)
    hda_verb(fd, nid, 0x71F, (cfg >> 24) & 0xFF)


def read_state(fd):
    vid = hda_verb(fd, 0x00, 0xF00, 0x00)
    if vid != EXPECTED_VENDOR:
        raise RuntimeError(f"Unexpected codec vendor ID: 0x{vid:08x}")
    pins = {f"0x{nid:02x}": hda_verb(fd, nid, 0xF1C, 0x00) for nid in PIN_NIDS}
    gpio = {
        "mask": hda_verb(fd, 0x01, 0xF16, 0x00),
        "dir": hda_verb(fd, 0x01, 0xF17, 0x00),
        "data": hda_verb(fd, 0x01, 0xF15, 0x00),
    }
    coefs = {f"0x{i:02x}": get_coef(fd, i) for i in range(NUM_COEFS)}
    return {"vendor": vid, "pins": pins, "gpio": gpio, "coefs": coefs}


def cmd_save():
    for _ in range(30):
        if os.path.exists(HWDEP_PATH):
            break
        time.sleep(0.5)
    if not os.path.exists(HWDEP_PATH):
        print(f"{HWDEP_PATH} not found after waiting", file=sys.stderr)
        return 1
    with open(HWDEP_PATH, "rb+", buffering=0) as f:
        state = read_state(f.fileno())
    if state["pins"].get("0x12") == 0x411111F0:
        print("Pin 0x12 already reset to default (0x411111f0); refusing to overwrite boot state.")
        return 0
    tmp = STATE_PATH + ".tmp"
    with open(tmp, "w") as out:
        json.dump(state, out, indent=2)
    os.replace(tmp, STATE_PATH)
    print(f"Saved ALC298 boot state to {STATE_PATH} (Pin 0x12=0x{state['pins']['0x12']:08x})")
    return 0


def cmd_restore():
    if not os.path.exists(STATE_PATH):
        print(f"No saved state at {STATE_PATH}; skipping restore.")
        return 0
    with open(STATE_PATH) as inp:
        saved = json.load(inp)
    time.sleep(0.5)
    with open(HWDEP_PATH, "rb+", buffering=0) as f:
        fd = f.fileno()
        cur = read_state(fd)
        restored_pins = []
        for k, val in saved["pins"].items():
            nid = int(k, 16)
            if cur["pins"].get(k) != val:
                set_pin_default(fd, nid, val)
                restored_pins.append(k)

        sg = saved["gpio"]
        cg = cur["gpio"]
        if sg != cg:
            hda_verb(fd, 0x01, 0x716, sg["mask"])
            hda_verb(fd, 0x01, 0x717, sg["dir"])
            hda_verb(fd, 0x01, 0x715, sg["data"])

        restored_coefs = []
        for k, val in saved["coefs"].items():
            idx = int(k, 16)
            if idx == 0:
                continue
            if cur["coefs"].get(k) != val:
                set_coef(fd, idx, val)
                restored_coefs.append(f"{k}:{cur['coefs'].get(k):#06x}->{val:#06x}")

        # Ensure Internal Mic (0x12, index 5 on Node 0x22) is selected if no 3.5mm headset is plugged in
        hp_sense = hda_verb(fd, 0x21, 0xF09, 0x00)
        if (hp_sense & 0x80000000) == 0:
            hda_verb(fd, 0x22, 0x701, 5)

    print(f"Restored ALC298 state: pins={len(restored_pins)} coefs={len(restored_coefs)}")
    if restored_coefs:
        print("Changed COEFs:", " ".join(restored_coefs[:25]))
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 2 or sys.argv[1] not in ("save", "restore"):
        print("Usage: alc298-suspend-fix.py [save|restore]", file=sys.stderr)
        sys.exit(2)
    sys.exit(cmd_save() if sys.argv[1] == "save" else cmd_restore())
