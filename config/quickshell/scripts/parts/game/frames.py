"""How many frames a second a game may draw. By itself as many as the fastest screen can show. Proton has the limit built in, so nothing goes into the game."""
import contextlib, json, re
from pathlib import Path
from . import builds, shelf
from .base import Bad, CONF, read, run, write

FILE = CONF / "ararya/game-frames.json"
MARK = "# Written by Ararya Game: the frame limit. Take this line out to keep the file as it is."

def hz():
    """the most that one of the screens can do, also when it is slower right now"""
    with contextlib.suppress(OSError, ValueError, LookupError, TypeError, AttributeError):
        all_ = json.loads(run("hyprctl", "monitors", "-j", timeout=4).stdout); out = [float(m["refreshRate"]) for m in all_]
        out += [float(r[1]) for m in all_ for x in m.get("availableModes", []) if (r := re.search(r"@([\d.]+)Hz", x))]
        return round(max(out))
    return 0

def chosen(): return str(shelf.table(FILE).get("limit", "screen"))

def limit():
    """a number, or 0 for none"""
    c = chosen(); return hz() if c == "screen" else int(c) if c.isdigit() else 0

def env(n):
    """the newest DXVK has one name for it, older ones have others, and DirectX 12 has its own"""
    return {"DXVK_CONFIG": ";".join(f"{k}.maxFrameRate={n}" for k in ("dxvk", "dxgi", "d3d9")), "DXVK_FRAME_RATE": str(n), "VKD3D_FRAME_RATE": str(n)} if n else {}

def put():
    """into every build of Proton, in the file that it reads for this. Launch options of a game go before it, and a file of yours stays"""
    n = limit()
    if not n and chosen() == "screen": return          # the screens did not answer, so it stays as it was
    text = f"{MARK}\nuser_settings = {json.dumps(env(n))}\n"
    for t in builds.installed():
        f = Path(t["path"]) / "user_settings.py"; old = read(f) if f.exists() else ""
        with contextlib.suppress(OSError):
            if old and MARK not in old: continue
            if n and old != text: write(f, text)
            elif not n and old: f.unlink()

def choose(v):
    if v not in ("screen", "none") and not (v.isdigit() and 15 <= int(v) <= 1000): raise Bad("Choose a number from 15 to 1000")
    with shelf.alone(FILE): write(FILE, json.dumps({"limit": v}))
    put(); return {"done": True}
