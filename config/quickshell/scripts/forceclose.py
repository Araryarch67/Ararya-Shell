#!/usr/bin/env python3
"""force-close: ends the app of a window that does not react anymore. Unsaved work in it is lost.
  forceclose.py            the window you are in
  forceclose.py ADDRESS    that window (0x...)
The kernel cannot end a program that waits inside a driver. Then it says so, and puts the window out of the way."""
import json, os, re, signal, subprocess, sys, time
from pathlib import Path

PROC = Path(os.environ.get("ARARYA_PROC") or "/proc")


def hypr(*a): return subprocess.run(["hyprctl", *a], capture_output=True, text=True, timeout=5).stdout
def look(what):
    try: return json.loads(hypr(what, "-j") or "null")
    except (ValueError, subprocess.TimeoutExpired): return None
def tell(title, text, hard=False): subprocess.run(["notify-send", "-a", "Force close", "-i", "process-stop", *(["-u", "critical"] if hard else []), title, text], capture_output=True)
def read(p):
    try: return Path(p).read_text(errors="replace")
    except OSError: return ""


def family(pid):
    """the program itself. A Flatpak is a small world of its own, and goes as a whole"""
    group = read(PROC / str(pid) / "cgroup").strip().rpartition(":")[2]
    if not re.search(r"/app-flatpak-[^/]+\.scope$", group): return [pid]
    return [pid, *(int(p) for p in read(f"/sys/fs/cgroup{group}/cgroup.procs").split() if int(p) not in (0, pid))]
def threads(pid):
    """the state of each thread, and where in the kernel it waits"""
    out = []
    for t in (PROC / str(pid) / "task").glob("*"):
        state = read(t / "stat").rpartition(") ")[2][:1]
        if state: out.append((state, read(t / "wchan").strip()))
    return out
def alive(pid): return any(s not in "ZX" for s, _ in threads(pid))
def held(pids): return [w for p in pids for s, w in threads(p) if s == "D"]


def main(address=""):
    w = next((c for c in look("clients") or [] if c["address"] == address), None) if address else look("activewindow")
    if not w or not w.get("pid") or w["pid"] < 2: return 1
    name, pids, denied = w.get("title") or w.get("class") or "The app", family(w["pid"]), False
    if len(name) > 40: name = w.get("class") or name[:40]
    if read(PROC / str(w["pid"]) / "comm").strip() in ("Hyprland", "qs", "quickshell", ".quickshell-wra"): tell("That is the desktop itself", "Nothing was closed"); return 1
    for p in pids:
        try: os.kill(p, signal.SIGKILL)
        except ProcessLookupError: pass
        except PermissionError: denied = True
    if denied: tell(f"{name} cannot be closed from here", "It runs with the rights of the system"); return 1
    end = time.monotonic() + 3
    while time.monotonic() < end and any(map(alive, pids)): time.sleep(.1)
    if not any(map(alive, pids)): return 0
    where = held(pids)
    if not where: tell(f"{name} is still closing", "It has been told to stop and needs a moment"); return 1
    hypr("dispatch", f'hl.dsp.window.move({{ window = "address:{w["address"]}", workspace = "special:stuck", follow = false }})')
    card = any(re.match(r"(os_acquire_|nv|rm_|_?uvm|amdgpu|i915|xe_|drm_|dma_fence)", x) for x in where)
    tell(f"{name} is stuck in the " + ("driver of the graphics card" if card else "kernel"),
        "Nothing can end it now, so its window is out of the way. " + ("Save your work and restart the computer: other apps that use the card will get stuck too" if card else "It ends by itself when the disk or device answers, or when you restart the computer"), True)
    return 2


if __name__ == "__main__": sys.exit(main(*sys.argv[1:2]))
