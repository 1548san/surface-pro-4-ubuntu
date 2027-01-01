#!/usr/bin/env python3
"""Automatically switch between PipeWire Speaker EQ (internal speakers) and
bit-exact Direct passthrough (3.5mm headphones) so headphones receive un-EQ'd
audio while keeping the exact same GNOME volume OSD style and independent volumes.
Leaves Bluetooth / USB / HDMI audio sinks untouched.
"""
import json
import select
import subprocess
import sys
import time

HW_SINK_NAME = "alsa_output.pci-0000_00_1f.3.analog-stereo"
HW_CARD_NAME = "alsa_card.pci-0000_00_1f.3"
EQ_SINK_NAME = "speaker_eq_sink"
HP_SINK_NAME = "headphone_raw_sink"


def get_pw_state():
    raw = subprocess.check_output(["pw-dump"], text=True)
    objs = json.loads(raw)

    hw_sink_id = None
    eq_sink_id = None
    hp_sink_id = None
    active_output_route = None
    default_sink = None

    for obj in objs:
        otype = obj.get("type")
        info = obj.get("info") or {}
        props = info.get("props") or obj.get("props") or {}

        if otype == "PipeWire:Interface:Node":
            name = props.get("node.name")
            if name == HW_SINK_NAME:
                hw_sink_id = obj.get("id")
            elif name == EQ_SINK_NAME:
                eq_sink_id = obj.get("id")
            elif name == HP_SINK_NAME:
                hp_sink_id = obj.get("id")
        elif otype == "PipeWire:Interface:Device":
            if props.get("device.name") == HW_CARD_NAME:
                for route in (info.get("params") or {}).get("Route") or []:
                    if route.get("direction") == "Output":
                        active_output_route = route.get("name")
                        break
        elif otype == "PipeWire:Interface:Metadata" and props.get("metadata.name") == "default":
            for m in obj.get("metadata") or []:
                if m.get("key") == "default.audio.sink":
                    val = m.get("value")
                    if isinstance(val, dict):
                        default_sink = val.get("name")

    return hw_sink_id, eq_sink_id, hp_sink_id, active_output_route, default_sink


def sync_route():
    try:
        hw_id, eq_id, hp_id, route, default_sink = get_pw_state()
    except Exception as e:
        print(f"pw-dump error: {e}", file=sys.stderr, flush=True)
        return

    if hw_id is None or eq_id is None or not route:
        return

    # Only manage switching when the active default is one of our built-in/virtual sinks
    managed = {HW_SINK_NAME, EQ_SINK_NAME, HP_SINK_NAME}
    if default_sink and default_sink not in managed:
        return

    is_headphones = "headphone" in route.lower()
    is_speaker = "speaker" in route.lower()

    if is_headphones:
        target_id = hp_id if hp_id is not None else hw_id
        target_name = HP_SINK_NAME if hp_id is not None else HW_SINK_NAME
        if default_sink != target_name:
            print(f"Headphones active ({route}) -> switching to {target_name} (id={target_id})", flush=True)
            subprocess.run(["wpctl", "set-default", str(target_id)], check=False)
            if hp_id is not None:
                subprocess.run(["wpctl", "set-mute", str(hw_id), "0"], check=False)
                subprocess.run(["wpctl", "set-volume", str(hw_id), "1.0"], check=False)
    elif is_speaker:
        if default_sink != EQ_SINK_NAME:
            print(f"Internal speakers active ({route}) -> switching to {EQ_SINK_NAME} (id={eq_id})", flush=True)
            subprocess.run(["wpctl", "set-default", str(eq_id)], check=False)
            subprocess.run(["wpctl", "set-mute", str(hw_id), "0"], check=False)
            subprocess.run(["wpctl", "set-volume", str(hw_id), "1.0"], check=False)


def main():
    for _ in range(10):
        try:
            hw_id, eq_id, _hp_id, route, _ = get_pw_state()
            if hw_id is not None and eq_id is not None and route:
                sync_route()
                break
        except Exception:
            pass
        time.sleep(0.5)

    while True:
        proc = subprocess.Popen(
            ["pw-mon", "--no-colors"],
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
            bufsize=1,
        )
        pending_sync = False
        last_event_time = 0.0
        try:
            fd = proc.stdout.fileno()
            while True:
                timeout = 0.2 if pending_sync else None
                r, _, _ = select.select([fd], [], [], timeout)
                if r:
                    line = proc.stdout.readline()
                    if not line:
                        break
                    if any(k in line for k in ("Route", "default.audio.sink", "analog-output", "speaker_eq_sink", "headphone_raw_sink", "alsa_card")):
                        pending_sync = True
                        last_event_time = time.monotonic()
                if pending_sync and (time.monotonic() - last_event_time) >= 0.15:
                    pending_sync = False
                    sync_route()
        except Exception as e:
            print(f"monitor loop error: {e}", file=sys.stderr, flush=True)
        finally:
            proc.terminate()
            try:
                proc.wait(timeout=2)
            except Exception:
                proc.kill()
        time.sleep(1.5)


if __name__ == "__main__":
    main()
