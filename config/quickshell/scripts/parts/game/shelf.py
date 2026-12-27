"""Windows programs you added yourself."""
import contextlib, fcntl, json, os, re, urllib.request
from pathlib import Path
from . import builds, running
from .base import Bad, CONF, HOME, read, run, write

def blank(**k):
    return {"size": 0, "tool": "", "options": "", "played": 0, "minutes": 0, "running": False, "prefix": "", "folder": "", "look": False, "advice": "", "cover": "", "hero": "", **k}

OWN = CONF / "ararya/games.json"

def table(f):
    """a list of ours. One that got damaged is put aside, so the next change does not write over it"""
    try:
        t = json.loads(read(f) or "{}")
        if isinstance(t, dict): return t
    except ValueError: pass
    with contextlib.suppress(OSError): os.replace(f, f.with_name(f.name + ".damaged"))
    return {}

@contextlib.contextmanager
def alone(f):
    """two at once, such as a game that ends while you add another, wait for each other"""
    f.parent.mkdir(parents=True, exist_ok=True)
    with open(f.with_name("." + f.name + ".lock"), "w") as l: fcntl.flock(l, fcntl.LOCK_EX); yield

def book(): return {k: g for k, g in table(OWN).items() if isinstance(g, dict) and {"name", "exe", "prefix"} <= set(g)}

def keep_book(b): write(OWN, json.dumps(b, indent=1, ensure_ascii=False))

@contextlib.contextmanager
def edit():
    with alone(OWN): b = book(); yield b; keep_book(b)

def inside(folder, folders):
    return any(os.path.realpath(p) in folders for p in (folder, folder / "pfx"))

def own_games(folders, dpi):
    out = {}
    for k, g in book().items():
        p = Path(g["prefix"])
        out["own:" + k] = blank(id="own:" + k, name=g["name"], tool=g.get("tool", ""), options=g.get("options", ""), played=g.get("played", 0), minutes=g.get("seconds", 0) // 60, running=inside(p, folders),
                                prefix=str(p) if (p / "drive_c").is_dir() else "", cover=g.get("cover", "") if os.path.isfile(g.get("cover", "")) else "", folder=str(Path(g["exe"]).parent), look=g.get("look", True), missing=not Path(g["exe"]).exists(), **{"from": "Added by you"})
    return out

def add(exe, name=""):
    f = Path(urllib.parse.unquote(exe[7:]) if exe.startswith("file://") else exe).expanduser()
    if not f.is_absolute() or not f.is_file() or f.suffix.lower() not in (".exe", ".msi", ".bat"): raise Bad("Choose a Windows program, a file that ends in .exe or .msi")
    if any(g["exe"] == str(f) for g in book().values()): raise Bad("This one is already here")
    dull = re.compile(r"(?i)^(bin(aries)?|win(32|64|dows)?|x64|x86|release|game|downloads?|desktop)$")
    name = name.strip() or (f.stem if re.search(r"(?i)setup|install", f.stem) else next((p.name for p in f.parents if p.name and not dull.match(p.name) and p != HOME and HOME in p.parents), f.stem))
    stem = re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")[:60] or "game"; k = stem; n = 2
    best = next((t["name"] for t in builds.installed() if t["own"]), "")
    with edit() as b:
        while k in b or (HOME / "Games/Ararya" / k).exists(): k = f"{stem}-{n}"; n += 1
        b[k] = {"name": name[:80], "exe": str(f), "prefix": str(HOME / "Games/Ararya" / k), "tool": best, "options": "", "look": True}
    return {"done": True, "id": "own:" + k}

def forget(app, all_=False):
    """out of the list. With all_, its Windows goes to the trash, never the folder of the game"""
    g = book().get(app[4:]) if app[:4] == "own:" else None
    if not g: raise Bad("Unknown game")
    p = Path(g["prefix"])
    if inside(p, running.busy()[2]): raise Bad("The game is running. Close it first.")
    if all_ and p.is_dir():
        if p.is_symlink() or p.parent != HOME / "Games/Ararya" or p in Path(g["exe"]).parents: raise Bad("The game itself is in there. Move it out first, or delete that folder yourself")
        if run("gio", "trash", str(p)).returncode: raise Bad("It could not be moved to the trash")
    with edit() as b: b.pop(app[4:], None)
    return {"done": True}

def change(app, new):
    """name and picture of a game you added"""
    if app[:4] != "own:": raise Bad("Unknown game")
    with edit() as b:
        if app[4:] not in b: raise Bad("Unknown game")
        for k, v in new.items():
            v = " ".join(str(v).split()) if k == "name" else str(v)
            if k == "name" and v: b[app[4:]]["name"] = v[:80]
            elif k == "cover" and (not v or Path(v).is_absolute() and Path(v).is_file() and Path(v).suffix.lower() in (".png", ".jpg", ".jpeg", ".webp")): b[app[4:]]["cover"] = v
            else: raise Bad("That picture can not be used" if k == "cover" else "That cannot be set")
    return {"done": True}
