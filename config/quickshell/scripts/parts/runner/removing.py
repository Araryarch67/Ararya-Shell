"""Removing a program, with its own uninstaller when it has one."""
import json, re, shutil, subprocess, time
from pathlib import Path
import game
from . import links, listing, mac, menu, orders, shelf, status, windows, wine
from .base import Bad, HOME, PICS, ROOT, RUN

def uninstaller(g):
    """the command Windows would use, from the registry"""
    at = wine.room(g["layer"]); at = at if (at / "system.reg").exists() else at / "pfx"; exe = Path(g["exe"]); home = exe.parent
    for f in ("system.reg", "user.reg"):
        for m in re.finditer(r"^\[(Software\\\\(?:Wow6432Node\\\\)?Microsoft\\\\Windows\\\\CurrentVersion\\\\Uninstall\\\\[^\]]+)\][^\n]*\n(.*?)(?=^\[|\Z)", game.read(at / f), re.M | re.S | re.I):
            v = {a.lower(): re.sub(r"\\(.)", r"\1", b) for a, b in re.findall(r'^"(\w+)"=(?:str\(2\):)?"((?:[^"\\]|\\.)*)"', m[2], re.M)}; cmd = v.get("uninstallstring", "")
            if not cmd or v.get("systemcomponent"): continue
            its = [links.unix(g["layer"], x.split(",")[0]) for x in (v.get("installlocation", ""), v.get("displayicon", ""), (re.match(r'"?([^"]+?\.exe)', cmd, re.I) or ["", ""])[1]) if x]
            its = [x if x.is_dir() else x.parent for x in its if x]
            # the folder of the program, but never one as wide as Program Files
            if any((x == home or x in home.parents or home in x.parents) and len(x.relative_to(links.drive(g["layer"])).parts) > 1 for x in its if links.drive(g["layer"]) in x.parents) or v.get("displayname", "").lower().startswith(g["name"].lower()): return cmd
    return ""

def remove_with(k, g, cmd):
    layer = g["layer"]; status.put(k, step="remove", words="Follow the steps in its window"); m = re.match(r'\s*"([^"]+)"\s*(.*)|\s*(.+?\.exe)\s*(.*)', cmd, re.I); exe, args = ((m[1] or m[3]), (m[2] or m[4] or "")) if m else (cmd, "")
    if "msiexec" in exe.lower(): a = ["msiexec", *windows.split(re.sub(r"(?i)/i\s*(?=\{)", "/x", args))]
    else:
        f = links.unix(layer, exe)
        if not f or not f.is_file(): raise Bad("Its uninstaller is gone")
        a = [str(f), *windows.split(args)]
    with open(RUN / f"{k}.log", "ab") as log:
        windows.ran(k, [*wine.wine(layer), *a], wine.env(layer, k), log, HOME)
        for _ in range(120):
            time.sleep(.5)
            if not windows.mates(k): break
    if Path(g["exe"]).exists(): return status.put(k, step="done", words="It is still installed", end=time.time())
    sweep(k); status.put(k, step="done", words="Removed", end=time.time())

def sweep(k):
    """out of the list; so is everything else of it that went away with it"""
    with shelf.edit() as b:
        for x in [x for x, g in b.items() if x == k or g["kind"] == "windows" and g.get("installed") and b[k]["kind"] == "windows" and Path(g["exe"]).parent == Path(b[k]["exe"]).parent and not Path(g["exe"]).exists()]:
            g = b.pop(x); menu.menu(x, None)
            if g.get("icon", "").startswith(str(PICS)): Path(g["icon"]).unlink(missing_ok=True)

def remove(k):
    g = shelf.book().get(k)
    if not g: raise Bad("Unknown program")
    if status.busy(status.status(k)): raise Bad("Close it first")
    if g["kind"] == "android":
        import emu; droid = emu.droid()
        if g["machine"] in {m["name"] for m in listing.phones()}:
            if not droid.alive(g["machine"]): raise Bad(f"Start {g['machine']} in Ararya Emulator first, then it can be taken off")
            code, said = droid.call(g["machine"], "uninstall", g["package"], t=60)
            if code and "Unknown package" not in said and "DELETE_FAILED_INTERNAL_ERROR" not in said: raise Bad("Android did not remove it: " + said[-120:])
    elif g["kind"] == "mac":
        at = ROOT / "apps" / k; at = at if at.is_dir() else Path(g["exe"]).parents[2]
        if at.is_dir() and ROOT in at.parents and subprocess.run(["gio", "trash", str(at)], capture_output=True).returncode: raise Bad("It could not be put in the trash")
    elif g.get("installed") and Path(g["exe"]).exists() and (cmd := uninstaller(g)): return orders.begin(k, g["name"], g.get("icon", ""), g["layer"], g["exe"], json.dumps({"g": g, "gone": cmd}))
    sweep(k); return {"done": True}

def fresh(layer):
    if layer not in ("wine", "proton", "mac"): raise Bad("Unknown layer")
    if wine.used(layer): raise Bad("Close its programs first")
    at = wine.room(layer)
    if layer == "wine" and shutil.which("wineserver"): subprocess.run(["wineserver", "-k"], env=wine.env(layer), capture_output=True); time.sleep(.3)
    if layer == "mac" and shutil.which("darling"): subprocess.run(["darling", "shutdown"], env=mac.mac_env(""), capture_output=True, timeout=20)
    if at.exists() and subprocess.run(["gio", "trash", str(at)], capture_output=True).returncode: raise Bad("It could not be put in the trash")
    with shelf.edit() as b:
        for k in [k for k, g in b.items() if g["kind"] != "android" and g.get("installed") and g["layer"] == layer and at in Path(g["exe"]).parents]: b.pop(k); menu.menu(k, None)
    return {"done": True}
