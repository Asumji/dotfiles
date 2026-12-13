#!/usr/bin/env python3
"""Corsair HS80 MAX: turn the flip-to-mute boom into a real microphone mute.

Without iCUE the headset only reports the flip in its own HID data, so Linux never
mutes anything. This listens to the headset's receiver and mutes / unmutes the
microphone in PipeWire: the headset's own source and the default source (EasyEffects'
processed mic when it runs), so recordings, voice chat and Noctalia all see it.

    hs80-micmute.py           run (started by Hyprland's autostart)
    hs80-micmute.py --debug   also print every report, to see what the headset sends

Needs read access to the receiver's /dev/hidraw*: system/etc/udev/rules.d/70-corsair-hs80.rules
"""
import glob
import os
import select
import subprocess
import sys
import time

VENDOR, PRODUCT = "1B1C", "0A97"      # Corsair HS80 MAX wireless receiver
MUTE_PREFIX = bytes.fromhex("030101a600")  # boom report; the next byte is 1 = up (muted), 0 = down
SOURCE_MATCH = ("hs80", "corsair")    # find the headset's mic among the PipeWire sources
DEBUG = "--debug" in sys.argv


def log(*args):
    print("hs80-micmute:", *args, flush=True)


def find_hidraw():
    """All hidraw nodes of the receiver (it has several interfaces)."""
    nodes = []
    for uevent in glob.glob("/sys/class/hidraw/hidraw*/device/uevent"):
        with open(uevent) as f:
            text = f.read().upper()
        if f"{VENDOR}:0000{PRODUCT}" in text:
            nodes.append("/dev/" + uevent.split("/")[4])
    return sorted(nodes)


def headset_source():
    """Name of the headset's microphone source, or None if it isn't there."""
    out = subprocess.run(["pactl", "list", "sources", "short"], capture_output=True, text=True).stdout
    for line in out.splitlines():
        name = line.split("\t")[1] if "\t" in line else ""
        if any(m in name.lower() for m in SOURCE_MATCH) and ".monitor" not in name:
            return name
    return None


def set_mute(muted):
    flag = "1" if muted else "0"
    targets = [t for t in (headset_source(), "@DEFAULT_SOURCE@") if t]
    for target in dict.fromkeys(targets):
        subprocess.run(["pactl", "set-source-mute", target, flag], capture_output=True)
    log("mic", "muted" if muted else "unmuted", "(" + ", ".join(targets) + ")")


def listen():
    nodes = find_hidraw()
    if not nodes:
        return False
    files = []
    for node in nodes:
        try:
            files.append(open(node, "rb", buffering=0))
        except PermissionError:
            log(f"no read access to {node} - is the udev rule installed? (see README)")
        except OSError:
            pass
    if not files:
        return False
    log("listening on", ", ".join(f.name for f in files))
    try:
        while True:
            ready, _, _ = select.select(files, [], [])
            for f in ready:
                data = f.read(64)
                if not data:          # receiver unplugged
                    return True
                if DEBUG:
                    log(f.name, data.rstrip(b"\0").hex(" "))
                if data.startswith(MUTE_PREFIX) and len(data) > len(MUTE_PREFIX):
                    set_mute(data[len(MUTE_PREFIX)] == 1)
    except OSError:                   # receiver unplugged
        return True
    finally:
        for f in files:
            f.close()


if __name__ == "__main__":
    # Keep running: wait for the receiver to (re)appear, e.g. after replugging it
    while True:
        listen()
        time.sleep(5)
