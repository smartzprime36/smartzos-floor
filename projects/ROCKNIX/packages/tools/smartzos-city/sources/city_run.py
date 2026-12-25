#!/usr/bin/env python3
"""Starts Tunnel City and watches its player from outside, through mpv's own control socket.

The player fix in bin/mpv adds --input-ipc-server, so this can ask mpv, without touching any
city file, whether its video output is configured and whether playback keeps moving.

usage: city_run.py SEAT.json
"""
import json
import os
import signal
import socket
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import city_mark as cm

SOCK = os.environ.get("SMARTZOS_MPV_SOCK", "/run/smartzos-city-mpv.sock")
CITY = os.environ.get("SMARTZOS_CITY_CMD", "/bin/bash /roms/ports/MovingCity.sh")
SCREEN_WAIT = float(os.environ.get("SMARTZOS_SCREEN_WAIT", "90"))   # seconds to get on screen; a guess
STALL = float(os.environ.get("SMARTZOS_STALL", "30"))               # seconds without player progress; a guess
stopping = False


def ask(prop):
    """Ask mpv one question. None if mpv is not there or does not answer within 2 seconds in all."""
    s = None
    try:
        s = socket.socket(socket.AF_UNIX)
        deadline = time.monotonic() + 2
        s.settimeout(2)
        s.connect(SOCK)
        s.sendall((json.dumps({"command": ["get_property", prop], "request_id": 7}) + "\n").encode())
        buf = b""
        while True:
            left = deadline - time.monotonic()
            if left <= 0:
                return None
            s.settimeout(left)
            chunk = s.recv(65536)
            if not chunk:
                return None  # mpv closed the socket
            buf += chunk
            while b"\n" in buf:
                line, buf = buf.split(b"\n", 1)
                if b'"request_id":7' in line.replace(b" ", b""):
                    r = json.loads(line)
                    return r.get("data") if r.get("error") == "success" else None
    except (OSError, ValueError):
        return None
    finally:
        if s is not None:
            s.close()


def shutting_down():
    try:
        return subprocess.run(["systemctl", "is-system-running"], capture_output=True, text=True,
                              timeout=3).stdout.strip() == "stopping"
    except (OSError, subprocess.SubprocessError):
        return False


def say(msg):
    print("smartzos-city: " + msg, file=sys.stderr, flush=True)


def end_city(child):
    try:
        os.killpg(child.pid, signal.SIGTERM)
    except OSError:
        pass
    try:
        child.wait(10)
    except subprocess.TimeoutExpired:
        try:
            os.killpg(child.pid, signal.SIGKILL)
        except OSError:
            pass
        child.wait()


def main(argv):
    global stopping
    with open(argv[1], encoding="utf-8") as f:
        seat = json.load(f)
    mark, kit = cm.path_for(seat), seat["manifest_sha256"]

    def on_term(sig, frame):
        global stopping
        stopping = True
    signal.signal(signal.SIGTERM, on_term)
    signal.signal(signal.SIGINT, on_term)

    try:
        os.unlink(SOCK)
    except OSError:
        pass
    child = subprocess.Popen(CITY.split(), start_new_session=True)
    began = time.monotonic()
    on_screen = False
    last_pos, last_move = None, time.monotonic()
    while True:
        rc = child.poll()
        if stopping:
            end_city(child)
            cm.write(mark, "stopped", kit, "the city was stopped by a shutdown, reboot or service stop")
            say("stopped; this does not count against the next start.")
            return 0
        if rc is not None:
            if stopping or shutting_down():
                # systemd stops the whole group at shutdown, so the city may end before our own stop signal arrives.
                cm.write(mark, "stopped", kit, "the city was stopped by a shutdown, reboot or service stop")
                say("stopped; this does not count against the next start.")
                return 0
            if on_screen:
                cm.write(mark, "closed", kit, "the city closed by itself after it was on screen", fails=0)
                say("closed after it was on screen (exit %d)." % rc)
                return 0
            cm.write(mark, "failed", kit, "the city ended before it reached the screen (exit %d)" % rc,
                     fails=cm.fails_after_failure(mark))
            say("ended before it reached the screen (exit %d). The games menu opens now." % rc)
            return 0
        now = time.monotonic()
        if not on_screen:
            if ask("vo-configured") is True:
                on_screen = True
                cm.write(mark, "on-screen", kit, "the city's player reported its video output configured", fails=0)
                say("the player reports its video output configured.")
                last_move = time.monotonic()
            elif now - began > SCREEN_WAIT:
                end_city(child)
                cm.write(mark, "failed", kit, "the city did not reach the screen within %d seconds" % SCREEN_WAIT,
                     fails=cm.fails_after_failure(mark))
                say("did not reach the screen within %d seconds; closed so the games menu can open." % SCREEN_WAIT)
                return 0
        else:
            pos = ask("time-pos")
            # Only a player that answers, with its playback position unchanged, counts as stuck.
            # No answer is not counted: the city's screensaver can stop the launcher and take the
            # player away on purpose, and a busy player may answer late.
            if pos is None:
                last_pos, last_move = None, time.monotonic()
            elif pos != last_pos:
                last_pos, last_move = pos, time.monotonic()
            elif time.monotonic() - last_move > STALL:
                end_city(child)
                # The start did reach the screen, so the next power-on may try the city again.
                cm.write(mark, "on-screen", kit, "the city's player stopped moving and was closed so the games menu could open",
                         fails=0)
                say("the player stopped moving for %d seconds; closed so the games menu can open." % STALL)
                return 0
        time.sleep(0.5)


if __name__ == "__main__":
    sys.exit(main(sys.argv))
