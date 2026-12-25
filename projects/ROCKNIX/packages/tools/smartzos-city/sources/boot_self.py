#!/usr/bin/env python3
"""Runs before the city, with no screen. Records the boot and decides if the city may start.

usage: boot_self.py SEAT.json     exit 0 = city may start, 1 = city stays closed

It also keeps the mark of the last start (city_mark.py). The city may try on up to 3 boots in a
row. After 3 starts in a row that never got the city on screen, the city stays closed and the
games menu opens, until the kit is updated or an empty file smartzos-city-retry is put on the
BOOT partition (which gives a fresh set of 3). A start that gets on screen, or a new kit, resets
the count. A shutdown or reboot during the start does not count; a freeze or power cut does.

SEAT.json is written by the installer:
  {"image_sha256": ..., "floor": ..., "kit_root": ..., "manifest": ..., "manifest_sha256": ...,
   "record_dir": ..., "need_files": [...], "need_programs": [...], "pad_name": ...}
manifest is the kit's manifest.json: {"files": [{"path": ..., "sha256": ...}, ...]}
"""
import hashlib
import json
import os
import shutil
import sys

import signal
import subprocess

import city_mark as cm
import first_stone as fs

SYS = os.environ.get("SMARTZOS_TEST_SYS", "/sys")
HERE = os.path.dirname(os.path.abspath(__file__))
PATH = os.path.join(HERE, "bin") + ":/usr/bin:/usr/sbin:/bin:/sbin"


def sha(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def safe(root, rel):
    p = os.path.realpath(os.path.join(root, rel))
    if os.path.isabs(rel) or not p.startswith(os.path.realpath(root) + os.sep):
        raise ValueError("manifest path leaves the kit: %s" % rel)
    return p


def self_check(seat):
    """Return the first problem in plain words, or None."""
    if sha(seat["manifest"]) != seat["manifest_sha256"]:
        return "the kit's file list was changed"
    with open(seat["manifest"], encoding="utf-8") as f:
        files = json.load(f)["files"]
    if not files:
        return "the kit's file list is empty"
    for e in files:
        p = safe(seat["kit_root"], e["path"])
        if not os.path.isfile(p):
            return "a city file is missing: %s" % e["path"]
        if sha(p) != e["sha256"]:
            return "a city file was changed: %s" % e["path"]
    for p in seat["need_files"]:
        if not os.path.isfile(p):
            return "a needed file is missing: %s" % p
    for name in seat["need_programs"]:
        if not shutil.which(name, path=PATH):
            return "a needed program is missing: %s" % name
    return None


def text(path):
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            return f.read().strip()
    except OSError:
        return None


def names(path):
    try:
        return sorted(os.listdir(path))
    except OSError:
        return []


def location():
    up = [n for n in names(SYS + "/class/net") if n != "lo" and text("%s/class/net/%s/operstate" % (SYS, n)) == "up"]
    return ("ok" if up else "absent"), {"roads": ",".join(up) or "none"}


def environment(seat):
    screens = [n for n in names(SYS + "/class/drm") if text("%s/class/drm/%s/status" % (SYS, n)) == "connected"]
    pads = [text("%s/class/input/%s/device/name" % (SYS, n)) for n in names(SYS + "/class/input") if n.startswith("event")]
    pad = seat["pad_name"] in pads
    batt = next((v for n in names(SYS + "/class/power_supply")
                 for v in [text("%s/class/power_supply/%s/capacity" % (SYS, n))] if v), None)
    st = os.statvfs(seat["kit_root"])
    facts = {"screen": ",".join(screens) or "none", "pad": "found" if pad else "missing",
             "battery_percent": batt or "unknown", "free_mb": str(st.f_bavail * st.f_frsize // 2**20)}
    return ("ok" if screens and pad else "fail"), facts


def main(argv):
    try:
        with open(argv[1], encoding="utf-8") as f:
            seat = json.load(f)
        d = seat["record_dir"]
        fs.begin(d, seat["image_sha256"], seat["floor"], seat["manifest_sha256"])
    except (IndexError, OSError, ValueError, KeyError, TypeError, fs.Refused) as e:
        print("The city is closed: the boot record could not begin (%s)." % e, file=sys.stderr)
        return 1
    mark, kit, flash = cm.path_for(seat), seat["manifest_sha256"], os.environ.get("SMARTZOS_FLASH", "/flash")
    prev = cm.read(mark)
    held = None
    fails = 0  # failed starts in a row before this one
    if prev == "unreadable":
        held = "the record of the last city start could not be read"
    elif isinstance(prev, dict) and prev.get("kit") == kit:
        if prev.get("boot_id") == cm.boot_id():
            fails = cm.stored_fails(prev) or 0  # a restart within the same boot: keep the count, never hold
        else:
            fails = cm.failures_before(prev)
            if fails >= cm.TRIES:
                held = "the city tried %d times in a row and did not get on screen" % cm.TRIES
    if held and prev != "unreadable" and cm.retry_asked(flash, prev):
        held, fails = None, 0
    elif held and prev == "unreadable" and cm.retry_stamp(flash):
        held, fails = None, 0
    if held:
        try:
            fs.act(d, "self", "fail", {"problem": "held closed: " + held})
        except (OSError, KeyError, fs.Refused):
            pass
        print("The city stays closed: %s. Your games still work. To try the city again, update the city kit, "
              "or put an empty file named smartzos-city-retry on the BOOT partition." % held, file=sys.stderr)
        return 1

    def on_term(sig, frame):
        # systemd stops this check at its time limit, and also at shutdown or reboot.
        try:
            state = subprocess.run(["systemctl", "is-system-running"], capture_output=True, text=True,
                                   timeout=3).stdout.strip()
        except (OSError, subprocess.SubprocessError):
            state = ""
        if state == "stopping":
            cm.write(mark, "stopped", kit, "the self-check was stopped by a shutdown or reboot")
        else:
            cm.write(mark, "failed", kit, "the self-check got stuck and was stopped",
                     fails=cm.fails_after_failure(mark))
        os._exit(1)
    signal.signal(signal.SIGTERM, on_term)
    # Flushed to the card before anything else runs, so a freeze or power cut leaves a trace.
    # The count of failed starts goes down with it, before anything else runs.
    cm.write(mark, "starting", kit, "the city start began", cm.retry_stamp(flash), fails)
    try:
        problem = self_check(seat)
    except (OSError, ValueError, KeyError, TypeError) as e:
        problem = "the check could not finish: %s" % e
    try:
        if problem:
            fs.act(d, "self", "fail", {"problem": problem})
            cm.write(mark, "closed", kit, "the self-check failed: %s" % problem)
            print("The city is closed: %s. Your games still work. Reinstall the city kit to fix it." % problem,
                  file=sys.stderr)
            return 1
        fs.act(d, "self", "ok", {})
        s, facts = location()
        fs.act(d, "location", s, facts)
        s, facts = environment(seat)
        fs.act(d, "environment", s, facts)
        # Nothing on this floor answers as the local mind yet, so this is absent, never "ok".
        fs.act(d, "thoughts", "absent", {"mind": "not asked"})
        if s == "fail":
            cm.write(mark, "closed", kit, "the self-check found no screen or no pad")
            print("The city is closed: screen %(screen)s, pad %(pad)s. Your games still work." % facts, file=sys.stderr)
            return 1
    except (OSError, KeyError, fs.Refused) as e:
        cm.write(mark, "closed", kit, "the boot record could not be written")
        print("The city is closed: the boot record could not be written (%s)." % e, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
