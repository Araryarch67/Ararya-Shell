"""What goes on: one file for each start, written by the process that looks after it."""
import json, os, time
from pathlib import Path
from .base import RUN

def status(k):
    try: return json.loads((RUN / f"{k}.json").read_text())
    except (OSError, ValueError): return {}

def busy(s):
    try: return bool(s.get("pid")) and not s.get("end") and b"runner.py" in Path(f"/proc/{s['pid']}/cmdline").read_bytes()
    except OSError: return False

def put(k, **new):
    RUN.mkdir(mode=0o700, parents=True, exist_ok=True); s = status(k) | new; t = RUN / f"{k}.new{os.getpid()}"; t.write_text(json.dumps(s)); t.replace(RUN / f"{k}.json")

def all_status():
    out = {}
    for f in RUN.glob("*.json") if RUN.is_dir() else []:
        s = status(f.stem)
        if s and not s.get("end") and not busy(s): s |= {"end": time.time(), "step": "failed", "words": "It ended unexpectedly"}
        if s: out[f.stem] = s
    return out

def watch():
    was = None
    while os.getppid() != 1:
        now = all_status()
        if now != was: was = now; print(json.dumps(now), flush=True)
        time.sleep(.3)
