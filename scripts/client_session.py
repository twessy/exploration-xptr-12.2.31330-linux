#!/usr/bin/env python3
"""Minimal realm selection, world entry, and the temporary 71330 RPE guard."""

import os
import struct
import subprocess
import sys
import time
from pathlib import Path

XDO = os.environ.get("MIDNIGHT_XDOTOOL") or "xdotool"
NAME_RVA = 0x4E35310
NAME = b"ClientCharacterCreate\0"


def log(message):
    print(f"[{time.strftime('%H:%M:%S')}] {message}", flush=True)


def xdo(*args):
    return subprocess.run([XDO, *map(str, args)], text=True, capture_output=True, check=True)


def find_base(pid):
    mem = os.open(f"/proc/{pid}/mem", os.O_RDONLY)
    try:
        with open(f"/proc/{pid}/maps") as mappings:
            for line in mappings:
                fields = line.split()
                if len(fields) < 2 or "r" not in fields[1]:
                    continue
                low = int(fields[0].split("-")[0], 16)
                try:
                    if os.pread(mem, 2, low) == b"MZ" and os.pread(mem, len(NAME), low + NAME_RVA) == NAME:
                        return low
                except OSError:
                    pass
    finally:
        os.close(mem)
    return None


def pointer(fd, address):
    data = os.pread(fd, 8, address)
    if len(data) != 8:
        raise OSError("short pointer read")
    return struct.unpack("<Q", data)[0]


def find_window():
    result = xdo("search", "--name", "World of Warcraft")
    windows = result.stdout.splitlines()
    return windows[0] if windows else None


def click_relative(window, x_fraction, y_fraction):
    geometry = xdo("getwindowgeometry", "--shell", window).stdout
    values = dict(line.split("=", 1) for line in geometry.splitlines() if "=" in line)
    width, height = int(values["WIDTH"]), int(values["HEIGHT"])
    xdo("mousemove", "--window", window, int(width * x_fraction), int(height * y_fraction))
    xdo("click", "--window", window, 1)


def realm_list_active(fd, base):
    realm_list = pointer(fd, base + 0x5C08FD0)
    return bool(realm_list and os.pread(fd, 1, realm_list + 0x60) == b"\x01")


def character_list_ready(fd, base):
    realm = pointer(fd, base + 0x5C08FE8)
    connected = realm and os.pread(fd, 1, realm + 0xC49) == b"\x01"
    return bool(connected and os.pread(fd, 1, base + 0x5C00253) == b"\x01")


def login_state_address(fd, base):
    index = struct.unpack("<I", os.pread(fd, 4, base + 0x57D1E28))[0]
    count = pointer(fd, base + 0x7DF5A28)
    if index >= count:
        return 0
    table = pointer(fd, base + 0x7DF5A20)
    if not table:
        return 0
    pair = struct.unpack("<QQ", os.pread(fd, 16, table + index * 16))
    if pair == (0, 0):
        return 0
    mask = (1 << 64) - 1

    def mix(value):
        value = ((value >> 33) ^ value) * 0xFF51AFD7ED558CCD & mask
        value = (value >> 33) ^ value
        value = value * 0xC4CEB9FE1A85EC53 & mask
        return (value >> 33) ^ value

    first, second = pair
    value_hash = (mix((first + second) & mask) + mix((first + 2 * second) & mask)) & mask
    bucket_mask = pointer(fd, base + 0x586CC50) - 1
    buckets = pointer(fd, base + 0x586CC58)
    if not buckets:
        return 0
    node = pointer(fd, buckets + (value_hash & bucket_mask) * 8)
    while node:
        if struct.unpack("<QQ", os.pread(fd, 16, node + 8)) == pair:
            return pointer(fd, node + 0x28)
        node = pointer(fd, node)
    return 0


def main():
    if len(sys.argv) != 2:
        raise SystemExit("usage: client_session.py CLIENT_PID")
    pid = int(sys.argv[1])
    base = None
    while base is None and Path(f"/proc/{pid}").exists():
        base = find_base(pid)
        if base is None:
            time.sleep(0.1)
    if base is None:
        return
    fd = os.open(f"/proc/{pid}/mem", os.O_RDWR)
    realm_selected = False
    realm_okay_attempted = False
    realm_selected_at = 0.0
    world_requested = False
    character_ready_since = None
    last_error_at = 0.0
    try:
        while Path(f"/proc/{pid}").exists():
            try:
                state = login_state_address(fd, base)
                if state:
                    reason = struct.unpack("<I", os.pread(fd, 4, state + 0xA7C))[0]
                    if reason >= 12 or reason == 10:
                        os.pwrite(fd, struct.pack("<I", 0), state + 0xA7C)
                        log("Temporary 71330 compatibility: replaced an invalid RPE reason with 0")
                if realm_list_active(fd, base):
                    window = find_window()
                    if window and not realm_selected:
                        xdo("windowactivate", "--sync", window)
                        click_relative(window, 0.5, 0.175)
                        time.sleep(0.15)
                        xdo("key", "--window", window, "Return")
                        realm_selected = True
                        realm_selected_at = time.monotonic()
                        log("Selected the first local realm")
                    elif window and not realm_okay_attempted and time.monotonic() - realm_selected_at >= 2:
                        xdo("windowactivate", "--sync", window)
                        click_relative(window, 0.5, 0.175)
                        time.sleep(0.15)
                        click_relative(window, 0.556, 0.725)
                        realm_okay_attempted = True
                        log("Submitted the selected local realm")
                else:
                    realm_selected = False
                    realm_okay_attempted = False
                if not world_requested and character_list_ready(fd, base):
                    if character_ready_since is None:
                        character_ready_since = time.monotonic()
                    delay = float(os.environ.get("WORLD_ENTRY_DELAY", "5"))
                    if time.monotonic() - character_ready_since >= delay:
                        window = find_window()
                        if window:
                            xdo("windowactivate", "--sync", window)
                            click_relative(window, 0.704, 0.27)
                            time.sleep(0.4)
                            click_relative(window, 0.5, 0.94)
                            world_requested = True
                            log("Dismissed the optional promotion and clicked Enter World")
                elif not character_list_ready(fd, base):
                    character_ready_since = None
            except (OSError, struct.error, subprocess.SubprocessError) as error:
                if not Path(f"/proc/{pid}").exists():
                    break
                now = time.monotonic()
                if now - last_error_at >= 5:
                    log(f"Waiting for readable client state: {error}")
                    last_error_at = now
            time.sleep(0.002)
    finally:
        os.close(fd)


if __name__ == "__main__":
    main()
