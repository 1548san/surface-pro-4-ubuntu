#!/usr/bin/env python3
"""Emit a single Print Screen (KEY_SYSRQ) key press via /dev/uinput to open GNOME's native Screenshot UI."""
import fcntl
import os
import struct
import subprocess
import time

UI_SET_EVBIT = 0x40045564
UI_SET_KEYBIT = 0x40045565
UI_DEV_SETUP = 0x405C5503
UI_DEV_CREATE = 0x5501
UI_DEV_DESTROY = 0x5502

EV_SYN = 0x00
EV_KEY = 0x01
SYN_REPORT = 0x00
KEY_SYSRQ = 99  # Print Screen

if not os.path.exists("/dev/uinput"):
    subprocess.run(["/sbin/modprobe", "uinput"], check=False)
    time.sleep(0.1)

fd = os.open("/dev/uinput", os.O_WRONLY | os.O_NONBLOCK)
try:
    fcntl.ioctl(fd, UI_SET_EVBIT, EV_KEY)
    fcntl.ioctl(fd, UI_SET_KEYBIT, KEY_SYSRQ)
    # struct uinput_setup: struct input_id (HHHH) + char name[80] + __u32 ff_effects_max
    setup = struct.pack("<HHHH80sI", 0x03, 0x1234, 0x5678, 1, b"Surface Screenshot Button", 0)
    fcntl.ioctl(fd, UI_DEV_SETUP, setup)
    fcntl.ioctl(fd, UI_DEV_CREATE)
    time.sleep(0.15)  # Give libinput/Mutter a moment to register virtual keyboard

    def send_event(ev_type, code, value):
        os.write(fd, struct.pack("qqHHi", 0, 0, ev_type, code, value))

    send_event(EV_KEY, KEY_SYSRQ, 1)
    send_event(EV_SYN, SYN_REPORT, 0)
    time.sleep(0.05)
    send_event(EV_KEY, KEY_SYSRQ, 0)
    send_event(EV_SYN, SYN_REPORT, 0)
    time.sleep(0.05)
    fcntl.ioctl(fd, UI_DEV_DESTROY)
finally:
    os.close(fd)
