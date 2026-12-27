"""Epic, GOG and Amazon, through Heroic."""
import hashlib, json, os, re
from pathlib import Path
from . import running, shelf, wine
from .base import Bad, CONF, read, write

HEROIC = CONF / "heroic"
SHOPS = {"legendary": "Epic", "gog": "GOG", "nile": "Amazon", "sideload": "Heroic"}

def heroic_settings(app):
    f = HEROIC / "GamesConfig" / f"{app}.json"
    try: t = json.loads(read(f) or "{}")
    except ValueError: t = {}
    return f, t, t.get(app) if isinstance(t.get(app), dict) else {}

def heroic_games(folders, dpi):
    out = {}
    for store, f in (("legendary", "store_cache/legendary_library.json"), ("gog", "store_cache/gog_library.json"), ("nile", "store_cache/nile_library.json"), ("sideload", "sideload_apps/library.json")):
        try: t = json.loads(read(HEROIC / f) or "{}")
        except ValueError: continue
        for g in t.get("library") or t.get("games") or []:
            app = str(g.get("app_name", ""))
            if not g.get("is_installed") or not re.fullmatch(r"[\w.-]+", app): continue
            s = heroic_settings(app)[2]; p = Path(s.get("winePrefix") or "/nowhere"); p = p / "pfx" if (p / "pfx").is_dir() else p
            pic = lambda k: next((str(x) for u in (g.get(k),) if u for x in (HEROIC / "images-cache").glob(hashlib.sha256(u.encode()).hexdigest() + "*") if x.suffix != ".err"), "")
            i = f"heroic:{store}:{app}"
            out[i] = shelf.blank(id=i, name=str(g.get("title") or app), tool=os.path.basename(os.path.dirname(s.get("wineVersion", {}).get("bin", ""))), running=shelf.inside(p, folders), prefix=str(p) if (p / "drive_c").is_dir() else "",
                           folder=str((g.get("install") or {}).get("install_path") or g.get("folder_name") or ""), look=wine.looks(p, dpi), cover=pic("art_square"), hero=pic("art_cover"), **{"from": SHOPS[store]})
    return out

def heroic_save(app, tool):
    if any((d / "comm").exists() and read(d / "comm").strip() == "heroic" for d in running.processes()): raise Bad("Close Heroic first, or it forgets this")
    f, t, s = heroic_settings(app)
    if tool: s["wineVersion"] = {"bin": tool["path"] + "/proton", "name": "Proton - " + os.path.basename(tool["path"]), "type": "proton"}
    else: s.pop("wineVersion", None)
    t[app] = s; t.setdefault("version", "v0"); t.setdefault("explicit", True)
    write(f, json.dumps(t, indent=2))
