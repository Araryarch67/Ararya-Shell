"""Games of Steam, with their pictures and size."""
import contextlib, json, os, subprocess
from pathlib import Path
from . import vdf, wine
from .base import ADVICE, Bad, NOT_GAMES, read, run, STEAM

def libraries():
    out = [STEAM]
    with contextlib.suppress(Bad):
        for _, v in vdf.dig(vdf.parse(read(STEAM / "steamapps/libraryfolders.vdf")), "libraryfolders"):
            if isinstance(v, list) and (p := Path(vdf.value(v, "path"))).is_dir() and not any(p.samefile(o) for o in out if o.exists()): out.append(p)
    return out

def local():
    """settings of the account used last"""
    ids = []
    with contextlib.suppress(Bad):
        users = [(vdf.value(v, "MostRecent", vdf.value(v, "AutoLogin")) == "1", int(vdf.value(v, "Timestamp", "0") or 0), int(k) - 76561197960265728) for k, v in vdf.dig(vdf.parse(read(STEAM / "config/loginusers.vdf")), "users") if k.isdigit()]
        ids = [str(u[2]) for u in sorted(users, reverse=True)]
    for i in ids:
        if (f := STEAM / "userdata" / i / "config/localconfig.vdf").exists(): return f
    found = sorted(STEAM.glob("userdata/[1-9]*/config/localconfig.vdf"), key=lambda f: f.stat().st_mtime, reverse=True)
    return found[0] if found else None

def art(app):
    d = STEAM / "appcache/librarycache"
    def find(*names):
        for n in names:
            for f in (*d.glob(f"{app}/{n}"), *d.glob(f"{app}/*/{n}"), *d.glob(f"{app}_{n}")): return str(f)
        return ""
    return {"cover": find("library_600x900.jpg", "library_capsule.jpg"), "hero": find("library_hero.jpg", "library_header.jpg", "header.jpg")}

def weight(p):
    n = 0
    for at, _, files in os.walk(p):
        for f in files:
            with contextlib.suppress(OSError): n += os.lstat(os.path.join(at, f)).st_size
    return n

def scale():
    try:
        m = json.loads(run("hyprctl", "monitors", "-j", timeout=4).stdout)
        return float(next((x for x in m if x.get("focused")), m[0])["scale"])
    except (OSError, ValueError, LookupError, TypeError, subprocess.SubprocessError): return 1.0

def steam_games(playing, dpi):
    if not (STEAM / "config").is_dir(): return {}, "", False
    main = vdf.parse(read(STEAM / "config/config.vdf"))
    picked = {k: vdf.value(v, "name") for k, v in vdf.dig(main, "InstallConfigStore", "Software", "Valve", "Steam", "CompatToolMapping") if isinstance(v, list)}
    f = local()
    apps = {k: v for k, v in vdf.dig(vdf.parse(read(f)), "UserLocalConfigStore", "Software", "Valve", "Steam", "apps") if isinstance(v, list)} if f else {}
    games = {}
    for lib in libraries():
        for m in (lib / "steamapps").glob("appmanifest_*.acf"):
            with contextlib.suppress(Bad):
                a = vdf.dig(vdf.parse(read(m)), "AppState"); app, name = vdf.value(a, "appid"), vdf.value(a, "name")
                if not app.isdigit() or NOT_GAMES.search(name): continue
                prefix = lib / "steamapps/compatdata" / app / "pfx"
                mine = apps.get(app, [])
                games[app] = {"id": app, "from": "Steam", "name": name, "size": int(vdf.value(a, "SizeOnDisk", "0") or 0), "tool": picked.get(app, ""), "options": vdf.value(mine, "LaunchOptions"), "played": int(vdf.value(mine, "LastPlayed", "0") or 0), "minutes": int(vdf.value(mine, "Playtime", "0") or 0),
                              "running": app in playing, "prefix": str(prefix) if prefix.is_dir() else "", "folder": str(lib / "steamapps/common" / vdf.value(a, "installdir")), "look": wine.looks(prefix, dpi), "advice": ADVICE.get(app, ""), **art(app)}
    return games, picked.get("0", ""), bool(f)
