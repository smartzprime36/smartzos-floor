#!/usr/bin/env python3
"""The mark of the last city start, kept in the installer's record folder.

States:
  starting   written and flushed to the card before the self-check and the city run
  on-screen  the city's player reported its video output configured
  closed     the city ended by itself after it was on screen, or the self-check
             finished and kept the city closed (a quick, clean refusal)
  stopped    the city or the self-check was stopped by systemd (shutdown, reboot, service stop)
  failed     the start ended, or ran out of time, before the city was on screen
  held       the city was kept closed because the start before never got on screen

Only "starting" and "failed" keep the city closed at the next power-on.
"""
import json
import os

BLOCKING = ("starting", "failed")


def boot_id():
    fake = os.environ.get("FIRST_STONE_TEST_BOOT_ID")  # tests only: lets one machine act as several boots
    if fake:
        return "test-" + fake
    try:
        with open("/proc/sys/kernel/random/boot_id", encoding="ascii") as f:
            return f.read().strip()
    except OSError:
        return "unknown"


def path_for(seat):
    return os.path.join(seat["record_dir"], "city-start.json")


def read(path):
    """Return the mark, None if there is none, or "unreadable"."""
    try:
        with open(path, encoding="utf-8") as f:
            m = json.load(f)
        return m if isinstance(m, dict) and "state" in m else "unreadable"
    except FileNotFoundError:
        return None
    except (OSError, ValueError):
        return "unreadable"


def write(path, state, kit, reason, retry=None):
    """Write the mark so that a power cut right after leaves either the old mark or the new one.

    retry is the stamp of the retry file already used up. If not given, the old mark's is kept.
    """
    if retry is None:
        old = read(path)
        retry = old.get("retry", "") if isinstance(old, dict) else ""
    d = os.path.dirname(os.path.abspath(path))
    os.makedirs(d, exist_ok=True)
    tmp = path + ".tmp"
    data = json.dumps({"state": state, "kit": kit, "boot_id": boot_id(), "reason": reason, "retry": retry}) + "\n"
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o644)
    try:
        os.write(fd, data.encode("utf-8"))
        os.fsync(fd)
    finally:
        os.close(fd)
    os.replace(tmp, path)
    dfd = os.open(d, os.O_RDONLY)
    try:
        os.fsync(dfd)
    finally:
        os.close(dfd)


def retry_stamp(flash):
    """The time stamp of an empty file smartzos-city-retry on BOOT, or "" if there is none."""
    try:
        return str(os.stat(os.path.join(flash, "smartzos-city-retry")).st_mtime_ns)
    except OSError:
        return ""


def retry_asked(flash, mark):
    """True if smartzos-city-retry is on BOOT and is not the one an earlier start already used.

    The file is left in place (BOOT may be read-only), so each start records its stamp.
    Stamps are only compared with each other, never with the clock: a computer writes local time
    on a FAT card, which can read as hours old here.
    """
    stamp = retry_stamp(flash)
    return bool(stamp) and stamp != mark.get("retry", "")
