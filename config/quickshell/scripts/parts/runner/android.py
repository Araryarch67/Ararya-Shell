"""Android apps, on a phone of Ararya Emulator."""
import time
from . import listing, menu, shelf, status
from .base import Bad

def phone(k, g, o):
    """the machine an app goes to, made when there is none"""
    import emu; droid = emu.droid(); name = o.get("machine") or g.get("machine", ""); have = {m["name"]: m for m in listing.phones()}
    if name not in have: name = ""
    if not name and not o.get("fetch"): name = next((m for m, d in have.items() if d["api"] >= g.get("least", 1) and (g.get("api") != "30" or d["api"] == 30)), "")
    if not name:
        api = str(o.get("api") or g.get("api") or "34")
        if not o.get("accept"): raise Bad("Android is not here yet")
        def say(word="", got=0, total=0, **_):
            if status.status(k).get("stopped"): raise Bad("Stopped")
            status.put(k, step="fetch", words=word, part_done=got / total if total else -1, got=got, total=total)
        droid.tell = say; status.put(k, step="fetch", words="Asking Google")
        try: droid.get(api, "accept")
        except droid.Stop as e: raise Bad(str(e))
        name = "Android" if "Android" not in have and not (emu.ROOT / "Android").exists() else f"Android {droid.VERSIONS[api][0].split()[-1]}"
        try: droid.create(name, {"kind": "android", "api": api, "ram": 4, "cpus": 4, "disk": 32})
        except (droid.Stop, emu.Stop) as e: raise Bad(str(e))
    return name

def work_android(k, g, o):
    import emu; droid = emu.droid(); name = phone(k, g, o)
    try:
        if not droid.alive(name): status.put(k, step="prepare", words="Starting Android. The first time takes a minute or two"); droid.start(name)
        t = time.time()
        while not droid.row(name, emu.read(name))["booted"]:
            if not droid.alive(name): raise Bad("Android stopped while it was starting")
            if status.status(k).get("stopped"): return status.put(k, step="done", words="Stopped", end=time.time())
            if time.time() - t > 420: raise Bad("Android does not get ready. Look in Ararya Emulator")
            time.sleep(.5)
        if o.get("install"):
            status.put(k, step="install", words="Installing it on Android"); droid.handle("apk", name, g["exe"])
            with shelf.edit() as b: b[k] = b.get(k, {}) | {x: g[x] for x in ("name", "exe", "package", "icon", "least", "api")} | dict(kind="android", machine=name, installed=True, menu=True, added=int(time.time())); row = b[k]
            menu.menu(k, row)
        status.put(k, step="run", words="Opening"); code, said = droid.call(name, "shell", "monkey", "-p", g["package"], "-c", "android.intent.category.LAUNCHER", "1", t=30)
        if code or "No activities found" in said: raise Bad("It is on Android, but it has nothing to open. Some apps only work in the background")
        with shelf.edit() as b: b[k]["played"] = int(time.time())
    except (droid.Stop, emu.Stop) as e: raise Bad(str(e))
    status.put(k, step="done", words=f"Open on {name}" + (", and in your app menu" if o.get("install") else ""), end=time.time())
