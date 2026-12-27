"""Turning a way on or off, and how its programs look. All are off until somebody turns them on."""
import contextlib, json, shutil, subprocess, time
from . import android, listing, orders, status, ways, windows, wine
from .base import Bad, HOME, missing, ROOT, RUN, tell, TYPES

OFF = lambda way: f"{ways.WAYS[way]} are turned off. Turn them on in Ararya Runner first"

def enable(way, o):
    if way not in ways.WAYS: raise Bad("There is no such way")
    d = ways.ways()[way]
    if d["trouble"]: raise Bad({"multilib": "Games need the 32-bit packages of Arch, which are off. Turn them on in Ararya Game, under Tools", "helper": "Darling comes from the AUR. That needs yay or paru", "kvm": "Android needs virtualization, which is off or missing here. It can often be turned on in the BIOS"}[d["trouble"]])
    if d["needs"]: return {"needs": d["needs"], "way": way}
    if way == "mac" or way == "android" and listing.phones(): ways.turn(way, True); return {"done": True, "on": True}
    if way == "android" and not o.get("accept"): raise Bad("Google asks you to accept the terms of the Android SDK first")
    return orders.begin("way-" + way, ways.WAYS[way], "", way, "", json.dumps({"way": way, "o": {x: o[x] for x in ("api", "accept") if x in o}}))

def disable(way):
    if way not in ways.WAYS: raise Bad("There is no such way")
    if wine.used(way): raise Bad("Close its programs first")
    ways.turn(way, False); return {"done": True}

def work_way(k, way, o):
    words = "On. A double click opens them now"
    if way == "android": android.phone(k, {}, o)
    else:
        with open(RUN / f"{k}.log", "ab") as log:
            wine.ready(k, way, log)
            if way == "wine" and not ways.direct(): words = dress_up(k, log) or words
    if status.status(k).get("stopped"): raise Bad("Stopped")
    ways.turn(way, True); status.put(k, step="done", words=words, end=time.time()); tell(ways.WAYS[way], words)

def dress_up(k, log):
    """DXVK and VKD3D-Proton in the Windows of Wine. Without them Wine draws DirectX by itself, only slower"""
    if not ways.vulkan(): return "On. This graphics card has no Vulkan 1.3, so Wine draws DirectX by itself, which is slower"
    if not shutil.which("winetricks"): return "On, without DXVK: winetricks is not installed"
    for verb, name in (("dxvk", "DXVK"), ("vkd3d", "VKD3D-Proton")):
        status.put(k, step="fetch", words=f"Getting {name} for DirectX", part_done=-1)
        if windows.ran(k, ["winetricks", "-q", verb], wine.env("wine", k), log, HOME): return f"On, but {name} could not be fetched. 3D programs are slower until you get it in Settings"
    with contextlib.suppress(OSError, subprocess.SubprocessError): subprocess.run(["wineserver", "-w"], env=wine.env("wine", k), timeout=60)      # it writes the registry when it leaves
    return "" if ways.direct() else "On, but DXVK did not settle in. 3D programs are slower until you get it in Settings"

def directx(what):
    f = ROOT / "nodx"
    if what == "off": ROOT.mkdir(parents=True, exist_ok=True); f.touch(); return {"done": True}
    if not ways.on("wine"): raise Bad(OFF("wine"))
    if wine.used("wine"): raise Bad("Close its programs first")
    f.unlink(missing_ok=True)
    if what == "on" and ways.direct(): return {"done": True}
    if m := missing(ways.extras("wine")): return {"needs": m, "way": "wine"}
    return orders.begin("way-wine", "DirectX", "", "wine", "", json.dumps({"way": "wine", "o": {}}))

def small(on):
    f = ROOT / "small"; ROOT.mkdir(parents=True, exist_ok=True); f.unlink(missing_ok=True) if on else f.touch(); return {"done": True}

def default(on=False):
    if on:
        for t in TYPES: subprocess.run(["xdg-mime", "default", "ararya-runner.desktop", t], capture_output=True)
    return all(subprocess.run(["xdg-mime", "query", "default", t], capture_output=True, text=True).stdout.strip() == "ararya-runner.desktop" for t in (TYPES[0], TYPES[4], TYPES[5], TYPES[6]))
