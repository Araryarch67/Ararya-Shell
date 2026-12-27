"""Parts of Windows that a program lacks."""
import json, shutil, time
from pathlib import Path
from . import orders, shelf, status, windows, wine
from .base import Bad, HOME, PARTS, RUN

def get_part(k, g, verb, setup):
    if not shutil.which("winetricks"): raise Bad("winetricks is not installed yet")
    name = next(n for _, v, n in PARTS if v == verb); layer = g["layer"]; status.put(k, step="fetch", words=f"Getting {name}", part_done=-1)
    with open(RUN / f"{k}.log", "ab") as log:
        wine.ready(k, layer, log); code = windows.ran(k, (["winetricks", "-q", verb] if layer == "wine" else ["umu-run", "winetricks", "-q", verb]), wine.env(layer, k), log, HOME)
    if status.status(k).get("stopped"): return status.put(k, step="done", words="Stopped", end=time.time())
    if code: raise Bad(f"{name} could not be installed. Is the internet working?")
    (RUN / f"{k}.log").write_text(""); status.put(k, part=None); windows.work_windows(k, g, setup)

def parts(k, verb):
    s = status.status(k); g = shelf.book().get(k) or {}
    if verb not in {v for _, v, _ in PARTS} or not s: raise Bad("Unknown part")
    if not shutil.which("winetricks"): return {"needs": ["winetricks"]}
    if not g:
        p = Path(s.get("file", "")); g = dict(name=s["name"], kind="windows", exe=str(p), layer=s["layer"], icon=s.get("icon", ""))
    return orders.begin(k, g["name"], g.get("icon", ""), g["layer"], g["exe"], json.dumps({"g": g, "verb": verb, "setup": not shelf.book().get(k)}))
