"""The Windows folder: made, dressed and kept ready."""
import contextlib, fcntl, os, shutil, subprocess, time
import game
from . import choices, status
from .base import Bad, ROOT

def room(layer): return ROOT / layer

def env(layer, k=""):
    e = os.environ | {"WINEPREFIX": str(room(layer)), "WINEDLLOVERRIDES": "winemenubuilder.exe=d" + (";d3d8,d3d9,d3d10core,d3d11,dxgi,d3d12,d3d12core=b" if layer == "wine" and (ROOT / "nodx").exists() else ""), "WINEDEBUG": os.environ.get("WINEDEBUG", "fixme-all"), "ARARYA_RUN": k}
    if layer == "proton":
        tool = next((t["path"] for t in game.installed() if t["own"]), ""); e |= {"GAMEID": "umu-default"} | ({"PROTONPATH": tool} if tool else {})
    return e

def wine(layer): return ["umu-run"] if layer == "proton" else ["wine"]
def used(layer, but=""): return any(status.busy(s) and s.get("layer") == layer and k != but for k, s in status.all_status().items())

def ready(k, layer, log):
    """makes Windows the first time, and fits its letters to the screen while nothing uses it"""
    at = room(layer); at.parent.mkdir(parents=True, exist_ok=True)
    with open(ROOT / f".{layer}", "w") as l:
        fcntl.flock(l, fcntl.LOCK_EX)
        if not (at / "user.reg").exists():
            status.put(k, step="prepare", words="Setting up Windows. Only this once" if layer == "wine" else "Getting Proton and setting up Windows. Only this once, it can take some minutes")
            if shutil.disk_usage(ROOT).free < (2 if layer == "wine" else 4) * 1_000_000_000: raise Bad("The disk is almost full. Make room in Ararya Disks first")
            at.mkdir(exist_ok=True)
            subprocess.run(["wineboot", "-i"] if layer == "wine" else ["umu-run", ""], env=env(layer, k), stdout=log, stderr=log, stdin=subprocess.DEVNULL, timeout=1800)
            if layer == "wine": subprocess.run(["wineserver", "-w"], env=env(layer), timeout=120)
            if not (at / "user.reg").exists(): raise Bad("Windows could not be set up. Is the disk full, or the internet away?")
            if layer == "wine" and not k.startswith("way-"): choices.dress_up(k, log)      # after starting over
        if not used(layer, k):
            on = not (ROOT / "small").exists(); dpi = round(game.scale() * 96)
            if game.looks(at, dpi) != on:
                if layer == "wine": subprocess.run(["wineserver", "-k"], env=env(layer), capture_output=True); time.sleep(.3)
                with contextlib.suppress(game.Bad): game.dress(at / "user.reg", on, dpi)
