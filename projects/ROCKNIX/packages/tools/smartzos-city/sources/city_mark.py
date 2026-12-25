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

Only "starting" and "failed" count as a failed start. The city may try on up to 3 boots in a
row; only after 3 failed starts in a row does it stay closed at the next power-on.

"fails" is how many starts in a row had failed before the start this mark belongs to, plus this
start itself once it is marked "failed". A mark left at "starting" (a freeze or power cut) counts
as one more failed start. A 0.4.2 mark has no "fails": a blocking one counts as 1 failed start.
"""
import json
import os

BLOCKING = ("starting", "failed")
TRIES = 3  # failed starts in a row before the city stays closed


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


def stored_fails(mark):
    """The "fails" number in a mark, or None if it has none it can use (a 0.4.2 mark, or a bad value)."""
    v = mark.get("fails") if isinstance(mark, dict) else None
    return v if isinstance(v, int) and not isinstance(v, bool) and v >= 0 else None


def failures_before(mark):
    """Failed starts in a row before the start that is about to begin, as this mark tells it.

    The caller has already checked that the mark is for this kit and an earlier boot.
    """
    if not isinstance(mark, dict):
        return 0
    state, n = mark.get("state"), stored_fails(mark)
    if state == "starting":  # that start never reported back: a freeze or a power cut
        return n + 1 if n is not None else 1
    if state == "failed":
        return n if n is not None else 1
    return n if n is not None else 0


def fails_after_failure(path):
    """The count to write when the start now under way turns out to have failed."""
    m = read(path)
    if not isinstance(m, dict):
        return 1
    n = stored_fails(m)
    if m.get("state") == "starting":
        return n + 1 if n is not None else 1
    if m.get("state") == "failed":  # already counted
        return n if n is not None else 1
    return failures_before(m) + 1


def write(path, state, kit, reason, retry=None, fails=None):
    """Write the mark so that a power cut right after leaves either the old mark or the new one.

    retry is the stamp of the retry file already used up. If not given, the old mark's is kept.
    fails is the count of failed starts in a row. If not given, the old mark's is kept.
    """
    old = read(path)
    if retry is None:
        retry = old.get("retry", "") if isinstance(old, dict) else ""
    if fails is None:
        fails = stored_fails(old)
        if fails is None:
            fails = 1 if isinstance(old, dict) and old.get("state") == "failed" else 0
    d = os.path.dirname(os.path.abspath(path))
    os.makedirs(d, exist_ok=True)
    tmp = path + ".tmp"
    data = json.dumps({"state": state, "kit": kit, "boot_id": boot_id(), "reason": reason, "retry": retry,
                      "fails": fails}) + "\n"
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
