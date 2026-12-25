#!/usr/bin/env python3
"""Shows one full-screen notice before the games menu starts. Reads only; writes nothing but the screen.

  notice.py closed SEAT.json   why the city stayed closed, taken from this boot's record
  notice.py card               a second card was left closed: labelled EASYROMS, or can't be read
  notice.py battery            low battery, only when it is at 10% or less and not charging

Any button closes it early. If anything here fails, the boot carries on without a notice.
"""
import fcntl
import glob
import json
import os
import select
import struct
import subprocess
import sys
import time

import first_stone as fs

HERE = os.path.dirname(os.path.abspath(__file__))
PICTURES = os.environ.get("SMARTZOS_TEST_PICTURES", os.path.join(HERE, "pictures"))
SYS = os.environ.get("SMARTZOS_TEST_SYS", "/sys")
CARD = os.environ.get("SMARTZOS_TEST_NOTE", "/run/smartzos-closed-card")
LOW = 10
EVENT = struct.Struct("llHHi")


def reason(seat_path, result):
    """Pick the picture. The full reason stays in the boot record and the system log."""
    if result == "timeout":
        return "closed-slow"
    try:
        with open(seat_path, encoding="utf-8") as f:
            d = json.load(f)["record_dir"]
        recs, _ = fs.read(os.path.join(d, fs.boots(d)[-1][1]))
        if not recs or recs[0]["boot_id"] != fs.boot_id():
            return "closed-record"
    except (OSError, ValueError, KeyError, IndexError, TypeError):
        return "closed-record"
    bad = next((r for r in recs if r["status"] == "fail"), None)
    if not bad:
        return "closed-record"
    if bad["act"] == "environment":
        return "closed-controls" if bad["facts"].get("pad") == "missing" else "closed-unfinished"
    problem = bad["facts"].get("problem", "")
    if problem.startswith("held closed: the record"):
        return "held-record"
    if problem.startswith("held closed:"):
        return "held-start"
    if problem.startswith("a needed program is missing"):
        return "not-ready"
    if problem.startswith("the check could not finish"):
        return "closed-unfinished"
    return "closed-file"


def turning_off():
    """True while the handheld shuts down or restarts. A stopped check is not a fault then."""
    try:
        out = subprocess.run(["systemctl", "is-system-running"], capture_output=True, text=True, timeout=3).stdout
    except (OSError, subprocess.SubprocessError):
        return False
    return out.strip() == "stopping"


def battery_low():
    for p in glob.glob(SYS + "/class/power_supply/*/"):
        kind, status, left = fs_text(p + "type"), fs_text(p + "status"), fs_text(p + "capacity")
        if kind == "Battery" and status == "Discharging" and left.isdigit():
            return int(left) <= LOW
    return False


def fs_text(path):
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            return f.read().strip()
    except OSError:
        return ""


def screen(fd):
    """Return (width, height, bits, first byte, bytes per line, colour masks)."""
    fake = os.environ.get("SMARTZOS_TEST_FB")
    if fake:
        return tuple(json.loads(fake))
    v = struct.unpack_from("20I", fcntl.ioctl(fd, 0x4600, bytes(160)))
    line = struct.unpack_from("I", fcntl.ioctl(fd, 0x4602, bytes(80)), 48)[0]
    masks = [((1 << v[i + 1]) - 1) << v[i] for i in (8, 11, 14)]
    return v[0], v[1], v[6], v[5] * line + v[4] * v[6] // 8, line, masks


def pixels(name, w, h, bits, masks):
    os.environ["PYGAME_HIDE_SUPPORT_PROMPT"] = "1"
    import pygame
    pic = pygame.image.load(os.path.join(PICTURES, name + ".png"))
    scale = min(w / pic.get_width(), h / pic.get_height())
    if scale != 1:
        pic = pygame.transform.smoothscale(pic, (int(pic.get_width() * scale), int(pic.get_height() * scale)))
    out = pygame.Surface((w, h), 0, bits, (*masks, 0))
    out.fill((7, 8, 13))
    out.blit(pic, ((w - pic.get_width()) // 2, (h - pic.get_height()) // 2))
    raw, pitch, used = out.get_buffer().raw, out.get_pitch(), w * bits // 8
    return [raw[y * pitch:y * pitch + used] for y in range(h)]


def pressed(fds, wait):
    ready, _, _ = select.select(fds, [], [], wait)
    for fd in ready:
        try:
            data = os.read(fd, EVENT.size * 64)
        except OSError:
            fds.remove(fd)
            continue
        for at in range(0, len(data) - EVENT.size + 1, EVENT.size):
            _, _, kind, _, value = EVENT.unpack_from(data, at)
            if kind == 1 and value == 1:
                return True
    return False


def show(name, seconds):
    fb = os.open(os.environ.get("SMARTZOS_TEST_FB_FILE", "/dev/fb0"), os.O_RDWR)
    w, h, bits, start, line, masks = screen(fb)
    if w < h or bits not in (16, 32):
        return  # a sideways or unusual screen: no notice
    rows = pixels(name, w, h, bits, masks)
    pads = []
    for p in glob.glob(os.environ.get("SMARTZOS_TEST_INPUT", "/dev/input/event*")):
        try:
            pads.append(os.open(p, os.O_RDONLY | os.O_NONBLOCK))
        except OSError:
            pass
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        # Drawn again each time, because start-up text can land on top of it.
        for y, row in enumerate(rows):
            os.pwrite(fb, row, start + y * line)
        if pressed(pads, 0.5):
            break


def main(argv):
    try:
        if argv[1:2] == ["battery"]:
            if battery_low():
                show("low-battery", 6)
        elif argv[1:2] == ["card"]:
            if os.path.exists(CARD):
                show("card-left-closed", 6)
        elif argv[1:2] == ["closed"] and len(argv) == 3:
            if turning_off():
                return 0
            show(reason(argv[2], os.environ.get("SERVICE_RESULT", "")), 12)
        else:
            print(__doc__, file=sys.stderr)
            return 2
    except Exception as e:  # a notice must never stop the boot
        print("notice not shown: %s: %s" % (type(e).__name__, e), file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
