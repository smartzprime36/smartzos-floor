#!/usr/bin/env python3
"""First Stone: a hash-chained record of each boot, in four acts. Standard library only.

  first_stone.py begin DIR --image SHA256 --floor NAME --kit SHA256
  first_stone.py act   DIR self|location|environment|thoughts ok|absent|fail [key=value ...]
  first_stone.py check DIR          read-only; exit 0 only if every boot is COMPLETE or SEALED

One file per boot: boot-000001.jsonl. Append-only. Each line carries the hash of the line before.
Never point DIR at the city's journal.
"""
import argparse
import hashlib
import json
import os
import re
import sys
import time

ACTS = ["self", "location", "environment", "thoughts"]
STATUS = ("ok", "absent", "fail")
ZERO = "0" * 64
NAME = re.compile(r"boot-(\d{6})\.jsonl")
HEX = re.compile(r"[0-9a-f]{64}")
FIELDS = {"v", "boot", "boot_id", "seq", "act", "status", "boottime_ns", "wall", "facts", "prev", "hash"}


class Refused(Exception):
    pass


def digest(rec):
    body = {k: v for k, v in rec.items() if k != "hash"}
    raw = json.dumps(body, sort_keys=True, separators=(",", ":"), ensure_ascii=True)
    return hashlib.sha256(raw.encode("ascii")).hexdigest()


def boot_id():
    fake = os.environ.get("FIRST_STONE_TEST_BOOT_ID")
    if fake:
        return "test-" + fake
    with open("/proc/sys/kernel/random/boot_id", encoding="ascii") as f:
        return f.read().strip()


def boots(d):
    return sorted((int(m.group(1)), n) for n in os.listdir(d) for m in [NAME.fullmatch(n)] if m)


def read(path):
    """Return (records, problem). A torn last line is reported, never repaired."""
    with open(path, "rb") as f:
        data = f.read()
    recs, prev = [], None
    lines = data.split(b"\n")
    torn = lines.pop() != b""
    for i, line in enumerate(lines):
        try:
            r = json.loads(line)
        except ValueError:
            return recs, "BROKEN: line %d is not readable" % (i + 1)
        if not isinstance(r, dict) or set(r) != FIELDS or r["v"] != 1:
            return recs, "BROKEN: line %d has the wrong fields" % (i + 1)
        if r["hash"] != digest(r):
            return recs, "BROKEN: line %d was changed" % (i + 1)
        if prev is not None:
            if r["prev"] != prev["hash"]:
                return recs, "BROKEN: line %d does not follow the line before" % (i + 1)
            if r["boot_id"] != prev["boot_id"] or r["boot"] != prev["boot"]:
                return recs, "BROKEN: line %d is from another boot" % (i + 1)
            if r["boottime_ns"] < prev["boottime_ns"]:
                return recs, "BROKEN: line %d is earlier than the line before" % (i + 1)
        want = "genesis" if i == 0 else ACTS[i - 1] if i <= 4 else None
        if r["seq"] != i or r["act"] != want or r["status"] not in STATUS:
            return recs, "BROKEN: line %d is out of order" % (i + 1)
        if i > 1 and recs[1]["status"] != "ok":
            return recs, "BROKEN: line %d was written after a failed self-check" % (i + 1)
        recs.append(r)
        prev = r
    if torn:
        return recs, "TORN: power was lost while a line was being written"
    if not recs:
        return recs, "TORN: the file is empty"
    return recs, None


def write(path, rec, new):
    rec["hash"] = digest(rec)
    line = json.dumps(rec, sort_keys=True, separators=(",", ":"), ensure_ascii=True) + "\n"
    flags = os.O_WRONLY | os.O_APPEND | ((os.O_CREAT | os.O_EXCL) if new else 0)
    fd = os.open(path, flags, 0o644)
    try:
        data = line.encode("ascii")
        if os.write(fd, data) != len(data):
            raise Refused("short write; storage may be full")
        os.fsync(fd)
    finally:
        os.close(fd)
    if new:
        dfd = os.open(os.path.dirname(os.path.abspath(path)), os.O_RDONLY)
        try:
            os.fsync(dfd)
        finally:
            os.close(dfd)


def stamp(rec):
    rec["boottime_ns"] = time.clock_gettime_ns(time.CLOCK_BOOTTIME)
    rec["wall"] = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
    return rec


def begin(d, image, floor, kit):
    for label, h in (("image", image), ("kit", kit)):
        if not HEX.fullmatch(h):
            raise Refused("%s hash must be 64 lowercase hex characters" % label)
    os.makedirs(d, exist_ok=True)
    have, bid = boots(d), boot_id()
    n, prev, before = 1, ZERO, "none"
    if have:
        last, name = have[-1]
        n = last + 1
        recs, problem = read(os.path.join(d, name))
        if recs and recs[0]["boot_id"] == bid:
            raise Refused("this boot already has a record")
        prev = recs[-1]["hash"] if recs else ZERO
        before = problem.split(":")[0].lower() if problem else "clean"
    write(os.path.join(d, "boot-%06d.jsonl" % n), stamp({
        "v": 1, "boot": n, "boot_id": bid, "seq": 0, "act": "genesis", "status": "ok",
        "facts": {"image_sha256": image, "floor": floor, "kit_sha256": kit, "last_boot": before},
        "prev": prev}), True)
    return n


def act(d, name, status, facts):
    have = boots(d)
    if not have:
        raise Refused("no boot has begun")
    n, fn = have[-1]
    path = os.path.join(d, fn)
    recs, problem = read(path)
    if problem:
        raise Refused(problem)
    if recs[0]["boot_id"] != boot_id():
        raise Refused("the newest record is from an earlier boot")
    if len(recs) == 5:
        raise Refused("all four acts are already recorded")
    if len(recs) > 1 and recs[1]["status"] != "ok":
        raise Refused("the self-check failed; the city stays sealed")
    if name != ACTS[len(recs) - 1]:
        raise Refused("next act is %s, not %s" % (ACTS[len(recs) - 1], name))
    if name == "self" and status == "absent":
        raise Refused("the self-check is ok or fail, never absent")
    write(path, stamp({"v": 1, "boot": n, "boot_id": recs[0]["boot_id"], "seq": len(recs), "act": name,
                       "status": status, "facts": facts, "prev": recs[-1]["hash"]}), False)


def check(d):
    out, prev_num, prev_hash, prev_state, good = [], None, ZERO, "none", True
    for n, fn in boots(d):
        recs, problem = read(os.path.join(d, fn))
        if problem:
            state = problem
        elif len(recs) == 5:
            state = "COMPLETE"
        elif len(recs) == 2 and recs[1]["status"] == "fail":
            state = "SEALED: the self-check failed and nothing ran after it"
        else:
            state = "INCOMPLETE: stopped after %s" % recs[-1]["act"]
        if prev_num is None and n != 1:
            state = "BROKEN: the records before boot %d are missing" % n
        elif prev_num is not None and n != prev_num + 1:
            state = "BROKEN: a boot record is missing before this one"
        elif recs and (recs[0]["boot"] != n or recs[0]["prev"] != prev_hash):
            state = "BROKEN: does not follow the boot before"
        elif recs and recs[0]["facts"].get("last_boot") != prev_state:
            state = "BROKEN: the boot before was changed after this one began"
        good = good and state.split(":")[0] in ("COMPLETE", "SEALED")
        out.append({"boot": n, "state": state, "acts": [r["act"] + "=" + r["status"] for r in recs[1:]],
                    "floor": recs[0]["facts"].get("floor") if recs else None})
        prev_num, prev_hash = n, recs[-1]["hash"] if recs else ZERO
        prev_state = problem.split(":")[0].lower() if problem else "clean"
    return {"ok": good and bool(out), "last_hash": prev_hash if out else None, "boots": out}


def main(argv=None):
    p = argparse.ArgumentParser(description="First Stone boot record")
    s = p.add_subparsers(dest="cmd", required=True)
    b = s.add_parser("begin")
    b.add_argument("dir")
    for o in ("--image", "--floor", "--kit"):
        b.add_argument(o, required=True)
    a = s.add_parser("act")
    a.add_argument("dir")
    a.add_argument("name", choices=ACTS)
    a.add_argument("status", choices=STATUS)
    a.add_argument("facts", nargs="*")
    c = s.add_parser("check")
    c.add_argument("dir")
    x = p.parse_args(argv)
    try:
        if x.cmd == "begin":
            print("boot %d begun" % begin(x.dir, x.image, x.floor, x.kit))
        elif x.cmd == "act":
            if any("=" not in f for f in x.facts):
                raise Refused("facts are written key=value")
            act(x.dir, x.name, x.status, dict(f.split("=", 1) for f in x.facts))
        else:
            r = check(x.dir)
            print(json.dumps(r, indent=2))
            return 0 if r["ok"] else 1
    except (Refused, OSError) as e:
        print("REFUSED: %s" % e, file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
