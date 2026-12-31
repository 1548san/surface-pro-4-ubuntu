#!/usr/bin/env python3
"""Surface Pro 4 power button handler: short press = lock screen, long press = GNOME shutdown dialog."""
import glob
import os
import pwd
import select
import struct
import subprocess
import sys
import time

EV_KEY = 1
KEY_POWER = 116
EVENT_STRUCT = struct.Struct("qqHHi")
LONG_PRESS_SEC = 1.0


def find_power_button_device():
    for name_path in sorted(glob.glob("/sys/class/input/event*/device/name")):
        try:
            name = open(name_path).read().strip()
        except OSError:
            continue
        if "Surface Pro" in name and "Buttons" in name:
            ev = name_path.split("/")[4]
            return f"/dev/input/{ev}"
    # Fallback: generic Power Button
    for name_path in sorted(glob.glob("/sys/class/input/event*/device/name")):
        try:
            name = open(name_path).read().strip()
        except OSError:
            continue
        if "Power Button" in name:
            ev = name_path.split("/")[4]
            return f"/dev/input/{ev}"
    return None


def get_active_gui_user():
    try:
        out = subprocess.check_output(
            ["loginctl", "list-sessions", "--no-legend"], text=True
        )
        for line in out.splitlines():
            parts = line.split()
            if len(parts) >= 4 and parts[3].startswith("seat"):
                uid = int(parts[1])
                user = parts[2]
                return uid, user
    except Exception:
        pass
    return 1000, pwd.getpwuid(1000).pw_name


def trigger_lock():
    subprocess.run(["loginctl", "lock-sessions"], check=False)


def trigger_shutdown_dialog():
    uid, user = get_active_gui_user()
    env = os.environ.copy()
    env["DBUS_SESSION_BUS_ADDRESS"] = f"unix:path=/run/user/{uid}/bus"
    env["XDG_RUNTIME_DIR"] = f"/run/user/{uid}"
    subprocess.Popen(
        [
            "runuser",
            "-u",
            user,
            "--",
            "env",
            f"DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/{uid}/bus",
            f"XDG_RUNTIME_DIR=/run/user/{uid}",
            "gdbus",
            "call",
            "--session",
            "--dest",
            "org.gnome.SessionManager",
            "--object-path",
            "/org/gnome/SessionManager",
            "--method",
            "org.gnome.SessionManager.Shutdown",
        ],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def main():
    while True:
        dev = find_power_button_device()
        if not dev:
            time.sleep(2)
            continue
        print(f"Listening for power button on {dev}", flush=True)
        try:
            fd = os.open(dev, os.O_RDONLY)
        except OSError as e:
            print(f"Failed to open {dev}: {e}", file=sys.stderr, flush=True)
            time.sleep(2)
            continue

        pressed_at = None
        long_fired = False
        try:
            while True:
                if pressed_at is not None and not long_fired:
                    timeout = max(0.0, LONG_PRESS_SEC - (time.monotonic() - pressed_at))
                else:
                    timeout = None

                r, _, _ = select.select([fd], [], [], timeout)
                if not r:
                    if pressed_at is not None and not long_fired:
                        long_fired = True
                        print("Long press detected -> opening shutdown dialog", flush=True)
                        trigger_shutdown_dialog()
                    continue

                data = os.read(fd, EVENT_STRUCT.size)
                if len(data) < EVENT_STRUCT.size:
                    break
                _, _, ev_type, code, value = EVENT_STRUCT.unpack(data)
                if ev_type == EV_KEY and code == KEY_POWER:
                    if value == 1:
                        pressed_at = time.monotonic()
                        long_fired = False
                    elif value == 0:
                        if pressed_at is not None and not long_fired:
                            print("Short press detected -> locking screen", flush=True)
                            trigger_lock()
                        pressed_at = None
                        long_fired = False
        except OSError:
            pass
        finally:
            os.close(fd)
            time.sleep(1)


if __name__ == "__main__":
    main()
