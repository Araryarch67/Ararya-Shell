"""Open, start, stop and change."""
import contextlib, json, os, shutil, signal, subprocess, time
from pathlib import Path
from . import android, choices, clicked, mac, menu, parts, removing, shelf, status, ways, windows, wine
from .base import alone, Bad, path, RUN, tell

def begin(k, name, icon, layer, file, *a):
    if status.busy(status.status(k)): raise Bad("It is open already")
    RUN.mkdir(mode=0o700, parents=True, exist_ok=True); (RUN / f"{k}.json").unlink(missing_ok=True); (RUN / f"{k}.log").write_text("")
    status.put(k, id=k, name=name, icon=icon, layer=layer, file=file, step="prepare", words="One moment", time=time.time(), pid=os.getpid(), end=0); alone("work", k, *a)
    for _ in range(100):
        if status.status(k).get("pid") != os.getpid(): break
        time.sleep(.02)
    return {"done": True, "id": k}

def run(p, o):
    d = clicked.look(p); k = d["id"]
    if d["trouble"]: raise Bad(d["trouble"])
    if d["kind"] != "windows" and not ways.on(d["kind"]): raise Bad(choices.OFF(d["kind"]))
    if d["kind"] == "android": return begin(k, d["name"], d["icon"], "android", str(p), json.dumps({"g": {x: d[x] for x in ("name", "package", "icon", "least", "api")} | {"exe": str(p)}, "o": {x: o[x] for x in ("machine", "api", "accept", "fetch") if x in o} | {"install": True}}))
    if d["kind"] == "mac":
        return begin(k, d["name"], d["icon"], "mac", str(p), json.dumps({"g": {x: d[x] for x in ("name", "icon", "app", "run", "pkg")} | {"exe": str(p), "kind": "mac"}, "setup": True}))
    layer = o.get("layer") or shelf.book().get(k, {}).get("layer") or d["layer"]
    if layer not in ("wine", "proton"): raise Bad("Unknown layer")
    g = dict(name=d["name"], kind="windows", exe=str(p), layer=layer, icon=d["icon"]); setup = o.get("setup", d["setup"])
    if not ways.on(layer): raise Bad(choices.OFF(layer))
    if not setup:
        with shelf.edit() as b: b[k] = {"menu": False, "added": int(time.time())} | b.get(k, {}) | g; g = b[k]
    return begin(k, g["name"], g["icon"], layer, str(p), json.dumps({"g": g, "setup": setup}))

def start(k):
    g = shelf.book().get(k)
    if not g: raise Bad("Unknown program")
    if not ways.on(way := g.get("layer") or g["kind"]): raise Bad(choices.OFF(way))
    if g["kind"] == "android": return begin(k, g["name"], g.get("icon", ""), "android", g["exe"], json.dumps({"g": g, "o": {}}))
    if not Path(g["exe"]).is_file(): raise Bad("The program is gone. Was it moved or removed?")
    return begin(k, g["name"], g.get("icon", ""), g["layer"], g["exe"], json.dumps({"g": g}))

def work(k, d):
    status.put(k, pid=os.getpid()); g = d.get("g") or {"name": "Ararya Runner"}
    try: choices.work_way(k, d["way"], d["o"]) if d.get("way") else android.work_android(k, g, d["o"]) if g.get("package") else removing.remove_with(k, g, d["gone"]) if d.get("gone") else parts.get_part(k, g, d["verb"], d.get("setup")) if d.get("verb") else (mac.work_mac if g["kind"] == "mac" else windows.work_windows)(k, g, d.get("setup", False))
    except (Bad, OSError, ValueError, KeyError, subprocess.SubprocessError) as e:
        if status.status(k).get("stopped"): return status.put(k, step="done", words="Stopped", part=None, end=time.time())
        words = str(e) if isinstance(e, Bad) else f"That did not work: {e}"; status.put(k, step="failed", words=words, part=None, end=time.time()); tell(g.get("name", "Ararya Runner"), words)

def opened(t):
    """a double click"""
    p = path(t); k = shelf.known(p)
    if k and shelf.book()[k]["kind"] == "windows" and ways.on(shelf.book()[k]["layer"]): return start(k)
    if subprocess.run(["qs", "ipc", "call", "runner", "open", str(p)], capture_output=True, timeout=10).returncode: raise Bad("Ararya Shell is not running")
    return {"done": True}

def stop(k):
    status.put(k, stopped=True)
    for sig, wait in ((signal.SIGTERM, 2.5), (signal.SIGKILL, 0)):
        for pid in windows.mates(k):
            if pid != os.getpid():
                with contextlib.suppress(OSError): os.kill(pid, sig)
        end = time.time() + wait
        while time.time() < end and windows.mates(k): time.sleep(.1)
    if status.status(k).get("layer") == "mac" and shutil.which("darling") and not wine.used("mac", k): subprocess.run(["darling", "shutdown"], env=mac.mac_env(k), capture_output=True, timeout=20)
    return {"done": True}

def quit_all():
    """for when something hangs and shows no window any more"""
    n = 0
    for k, s in status.all_status().items():
        if status.busy(s) and s.get("layer") in ("wine", "proton"): stop(k); n += 1
    if wine.room("wine").is_dir() and shutil.which("wineserver"): subprocess.run(["wineserver", "-k"], env=wine.env("wine"), capture_output=True, timeout=20)
    return {"done": True, "closed": n}

def change(k, new):
    with shelf.edit() as b:
        if k not in b: raise Bad("Unknown program")
        for x, kind in (("name", str), ("menu", bool), ("layer", str), ("args", str)):
            if x in new:
                if not isinstance(new[x], kind) or x == "name" and not new[x].strip() or x == "layer" and (new[x] not in ("wine", "proton") or b[k].get("installed")): raise Bad("That cannot be set")
                if x == "layer" and not ways.on(new[x]): raise Bad(choices.OFF(new[x]))
                b[k][x] = new[x].strip()[:400] if kind is str else new[x]
        g = b[k]
    menu.menu(k, g); return {"done": True}
