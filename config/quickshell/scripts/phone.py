#!/usr/bin/env python3
"""Phones through KDE Connect (JSON).
  phone.py list | refresh | off
  phone.py pair|accept|refuse|unpair|ring|clipboard|browse ID | send ID FILE... | text ID WORDS"""
import json, os, re, signal, subprocess, sys, time
from pathlib import Path

BUS, ROOT, KDE = "org.kde.kdeconnect", "/modules/kdeconnect", "org.kde.kdeconnect"


def bus(*a):
    p = subprocess.run(["busctl", "--user", "--json=short", *a], capture_output=True, text=True, timeout=25)
    if p.returncode: raise RuntimeError(p.stderr.strip()[:200])
    return json.loads(p.stdout)["data"] if p.stdout.strip() else None
def call(path, iface, method, *a): return bus("call", BUS, ROOT + path, KDE + iface, method, *a)
def get(path, iface, name, other=None):
    try: return bus("get-property", BUS, ROOT + path, KDE + iface, name)
    except RuntimeError: return other
def awake(): return bus("call", "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "NameHasOwner", "s", BUS)[0]


def ready():
    """The first call starts KDE Connect, and it answers a moment before it is really there."""
    end = time.monotonic() + 8
    while True:
        try: return call("", ".daemon", "announcedName")[0]
        except RuntimeError:
            if time.monotonic() > end: raise
            time.sleep(0.3)


def listing():
    out = []
    for i in call("", ".daemon", "devices")[0]:
        p = f"/devices/{i}"
        paired, near = get(p, ".device", "isPaired", False), get(p, ".device", "isReachable", False)
        if not paired and not near: continue
        d = {"id": i, "name": " ".join(str(get(p, ".device", "name", "Phone")).split())[:60] or "Phone", "signal": -1, "type": get(p, ".device", "type", "phone"), "paired": paired, "near": near, "battery": -1, "charging": False,
             "asks": get(p, ".device", "isPairRequestedByPeer", False), "asked": get(p, ".device", "isPairRequested", False), "key": ""}
        if d["asks"] or d["asked"]:
            k = get(p, ".device", "verificationKey", "")
            d["key"] = k if isinstance(k, str) else ""
        if paired and near: d["battery"], d["charging"] = get(p + "/battery", ".device.battery", "charge", -1), get(p + "/battery", ".device.battery", "isCharging", False)
        if paired and near and (s := get(p + "/connectivity_report", ".device.connectivity_report", "cellularNetworkStrength", -1)) is not None: d["signal"] = s if isinstance(s, int) else -1
        out.append(d)
    return sorted(out, key=lambda d: (not d["paired"], not d["near"], d["name"]))


def run(what, i, files):
    p = f"/devices/{i}"
    if what == "pair": call(p, ".device", "requestPairing")
    elif what == "accept": call(p, ".device", "acceptPairing")
    elif what == "refuse": call(p, ".device", "cancelPairing")
    elif what == "unpair": call(p, ".device", "unpair")
    elif what == "ring": call(p + "/findmyphone", ".device.findmyphone", "ring")
    elif what == "clipboard": call(p + "/clipboard", ".device.clipboard", "sendClipboard")
    elif what == "send":
        for f in files:
            if not Path(f).is_file(): return {"error": f"{os.path.basename(f)} is not a file"}
        for f in files: call(p + "/share", ".device.share", "shareUrl", "s", Path(f).resolve().as_uri())
        return {"done": True, "sent": len(files)}
    elif what == "text":
        words = " ".join(files).strip()[:20_000]
        if not words: return {"error": "There is nothing to send"}
        if re.fullmatch(r"https?://\S+", words): call(p + "/share", ".device.share", "shareUrl", "s", words)
        else: call(p + "/share", ".device.share", "shareText", "s", words)
    elif what == "browse":
        if not call(p + "/sftp", ".device.sftp", "mountAndWait")[0]: return {"error": "The phone did not open its files. Allow it in KDE Connect on the phone"}
        subprocess.Popen(["xdg-open", call(p + "/sftp", ".device.sftp", "mountPoint")[0]], start_new_session=True)
    else: return {"error": "Unknown"}
    return {"done": True}


a = sys.argv[1:]
try:
    if not Path("/usr/share/dbus-1/services/org.kde.kdeconnect.service").exists(): r = {"missing": True}
    elif a == ["list"]: name = ready(); r = {"list": listing(), "name": name}
    elif a == ["refresh"]: ready(); call("", ".daemon", "forceOnNetworkChange"); r = {"done": True}
    elif a == ["off"]:
        if awake(): os.kill(bus("call", "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "GetConnectionUnixProcessID", "s", BUS)[0], signal.SIGTERM)
        r = {"done": True}
    elif len(a) >= 2 and re.fullmatch(r"\w+", a[1]): r = run(a[0], a[1], a[2:])
    else: sys.exit(__doc__)
except (RuntimeError, subprocess.TimeoutExpired, OSError) as e: r = {"error": str(e)[:200] or "KDE Connect did not answer"}
print(json.dumps(r))
