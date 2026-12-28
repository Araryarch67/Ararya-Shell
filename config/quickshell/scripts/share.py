#!/bin/sh
''''exec python3 -I "$0" "$@" # sh starts Python, wherever it is: the env of BusyBox cannot take options '''
"""Asks the shell what to share. xdg-desktop-portal-hyprland starts this in place of hyprland-share-picker (see hypr/xdph.conf).
What can be shared comes in through the environment, the answer goes out as one line. Without the shell the usual picker opens."""
import json, os, shutil, signal, subprocess, sys, tempfile, time
from pathlib import Path


def usual():
    os.execvp("hyprland-share-picker", ["hyprland-share-picker", *sys.argv[1:]])


def windows(text):
    out = []
    while "[HA>]" in text:
        one, text = text.split("[HA>]", 1)
        try:
            ident, rest = one.split("[HC>]", 1); app, rest = rest.split("[HT>]", 1); title, address = rest.rsplit("[HE>]", 1)
            out.append({"id": int(ident), "app": app, "title": title, "address": f"{int(address):x}"})
        except ValueError: pass
    return out


def word(b):
    """LENGTH:TEXT, counted in bytes, and what comes after it."""
    n, rest = b.split(b":", 1)
    return rest[:int(n)].decode(errors="replace"), rest[int(n):]


def screens(b):
    out = []
    try:
        while b:
            name, b = word(b)
            here, b = b[1:].split(b";", 1)
            x, y, w, h = (int(v) for v in here.split(b":"))
            out.append({"name": name, "x": x, "y": y, "w": w, "h": h})
    except ValueError: pass
    return out


def spaces(b):
    out = []
    try:
        while b:
            ident, b = b.split(b"[HN>]", 1); name, b = word(b)
            count, b = b.removeprefix(b"[HM>]").split(b":", 1)
            on = []
            for _ in range(int(count)): o, b = word(b); on.append(o)
            b = b.removeprefix(b"[HE>]")
            out.append({"id": int(ident), "name": name, "on": on})
    except ValueError: pass
    return out


def shell(*a):
    try: r = subprocess.run(["qs", "ipc", "call", "share", *a], capture_output=True, text=True, timeout=4, stdin=subprocess.DEVNULL)
    except (OSError, subprocess.TimeoutExpired): return ""
    return r.stdout.strip() if r.returncode == 0 else ""


def main():
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))       # so the folder below goes away
    env = os.environb
    ask = {"windows": windows(os.environ.get("XDPH_WINDOW_SHARING_LIST", "")), "screens": screens(env.get(b"XDPH_OUTPUT_SHARING_LIST", b"")),
           "spaces": spaces(env.get(b"XDPH_WORKSPACE_SHARING_LIST_V3", b"")), "remember": "--allow-token" in sys.argv}
    if not shutil.which("qs"): usual()
    home = Path(tempfile.mkdtemp(prefix="ararya-share-", dir=os.environ.get("XDG_RUNTIME_DIR")))       # only its owner can look inside
    said = None
    try:
        (home / "ask.json").write_text(json.dumps(ask))
        if shell("ask", str(home), str(os.getpid())) == "ok":
            answer, look = home / "answer", time.monotonic() + 2
            while said is None:
                time.sleep(0.05)
                if answer.exists() and (t := answer.read_text()).endswith("\n"): said = t.strip()
                elif time.monotonic() > look:
                    if shell("asking", str(home)) != "yes" and not answer.exists(): break           # the shell is gone
                    look = time.monotonic() + 2
    finally: shutil.rmtree(home, ignore_errors=True)
    if said is None: usual()
    if said != "cancel": print("[SELECTION]" + said, flush=True)


main()
