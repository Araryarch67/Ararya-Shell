"""Windows programs you added yourself."""
import contextlib, fcntl, json, os, re, struct, urllib.parse
from pathlib import Path
import peek
from . import builds, faces, running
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

def book(): return {k: apart(g) for k, g in table(OWN).items() if isinstance(g, dict) and {"name", "exe", "prefix"} <= set(g)}

def apart(g):
    """what tells a launcher which game to start stands on its own. 1.12 and 1.13 kept it among the launch options"""
    if g.get("starts") and "args" not in g:
        m = re.search(r"(?:^|\s)(--game=\w+)(?=\s|$)", g.get("options", "")); g["args"] = m[1] if m else ""
        if m:
            g["options"] = (g["options"][:m.start()] + g["options"][m.end():]).strip()
            if g["options"] == "%command%": g["options"] = ""
    return g

def keep_book(b): write(OWN, json.dumps(b, indent=1, ensure_ascii=False))

@contextlib.contextmanager
def edit():
    with alone(OWN): b = book(); yield b; keep_book(b)

def inside(folder, folders):
    return any(os.path.realpath(p) in folders for p in (folder, folder / "pfx"))

SETUP = re.compile(r"(?i)set-?up|install")

def installer(g):
    """its program only puts another one into the Windows folder"""
    f = Path(g["exe"]); return Path(g["prefix"]) not in f.parents and (f.suffix.lower() == ".msi" or bool(SETUP.search(f.stem)))

def starts(g):
    """a game that its launcher starts"""
    return bool(g.get("starts"))

def own_games(folders, dpi, shops):
    out = {}; b = book(); homes = [g["prefix"] for g in b.values()]
    mine = running.ours() if len(set(homes)) < len(homes) else set()
    for k, g in b.items():
        p = Path(g["prefix"]); on = inside(p, folders)
        # two in one Windows folder: the one that was started from here
        if on and homes.count(g["prefix"]) > 1 and any("own:" + x in mine for x, o in b.items() if o["prefix"] == g["prefix"]): on = "own:" + k in mine
        cover = g.get("cover", "") if os.path.isfile(g.get("cover", "")) else ""
        out["own:" + k] = blank(id="own:" + k, name=g["name"], tool=g.get("tool", ""), options=g.get("options", ""), args=g.get("args", ""), played=g.get("played", 0), minutes=g.get("seconds", 0) // 60, running=on,
                                prefix=str(p) if (p / "drive_c").is_dir() else "", cover=cover or (g["icon"] if os.path.isfile(g.get("icon", "")) else ""), mine=bool(cover), exe=g["exe"], installer=installer(g), launcher=shops.get(g["prefix"], ("", ""))[1] == "own:" + k, folder=str(Path(g["exe"]).parent), look=g.get("look", True), missing=not Path(g["exe"]).exists(), **{"from": shops[g["prefix"]][0] if g["prefix"] in shops and Path(g["prefix"]) in Path(g["exe"]).parents else "Added by you"})
    return out

def program(exe):
    f = Path(urllib.parse.unquote(exe[7:]) if exe.startswith("file://") else exe).expanduser()
    if not f.is_absolute() or not f.is_file() or f.suffix.lower() not in (".exe", ".msi", ".bat"): raise Bad("Choose a Windows program, a file that ends in .exe or .msi")
    if any(g["exe"] == str(f) and not g.get("link") for g in book().values()): raise Bad("This one is already here")
    return f

def home_of(f):
    """the Windows folder of ours that a program is installed in"""
    at = next((p.parent for p in f.parents if p.name == "drive_c"), None)
    return at if at and at.parent == HOME / "Games/Ararya" else None

def free(name, b):
    stem = re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")[:60] or "game"; k = stem; n = 2
    while k in b or (HOME / "Games/Ararya" / k).exists(): k = f"{stem}-{n}"; n += 1
    return k

def called(f):
    """a good name for a program"""
    if SETUP.search(f.stem):
        with contextlib.suppress(OSError, ValueError, IndexError, KeyError, struct.error):
            said = SETUP.split(peek.windows(f)["name"])[0].strip(" -_.")
            if f.suffix.lower() == ".exe" and len(said) > 1: return said
        return re.sub(r"[_\s]+", " ", SETUP.split(f.stem)[0]).strip(" -.") or f.stem
    dull = re.compile(r"(?i)^(bin(aries)?|win(32|64|dows)?|x64|x86|release|game|downloads?|desktop|drive_c|program files.*)$")
    return next((p.name for p in f.parents if p.name and not dull.match(p.name) and p != HOME and HOME in p.parents), f.stem)

def add(exe, name=""):
    f = program(exe); name = name.strip() or called(f)
    best = next((t["name"] for t in builds.installed() if t["own"]), "")
    with edit() as b:
        k = free(name, b); at = home_of(f); near = next((g for g in b.values() if at and g["prefix"] == str(at)), {})
        b[k] = {"name": name[:80], "exe": str(f), "prefix": str(at or HOME / "Games/Ararya" / k), "tool": near.get("tool", best), "options": "", "look": near.get("look", True)}
    pic = faces.keep("own:" + k, faces.icon(f)) if f.suffix.lower() == ".exe" else ""
    if pic:
        with edit() as b:
            if k in b: b[k]["icon"] = pic
    return {"done": True, "id": "own:" + k}

def move(k, exe):
    """another program for a game that is here, such as what its installer installed. Its saves stay"""
    f = program(exe); at = home_of(f); pic = faces.keep("own:" + k, faces.icon(f)) if f.suffix.lower() == ".exe" else ""
    with edit() as b:
        b[k]["exe"] = str(f); [b[k].pop(x, None) for x in ("link", "args", "starts")]
        if at: b[k]["prefix"] = str(at)
        if pic: b[k]["icon"] = pic

def forget(app, all_=False):
    """out of the list. With all_, its Windows goes to the trash, never the folder of the game"""
    g = book().get(app[4:]) if app[:4] == "own:" else None
    if not g: raise Bad("Unknown game")
    p = Path(g["prefix"])
    if inside(p, running.busy()[2]): raise Bad("The game is running. Close it first.")
    if all_ and p.is_dir():
        if other := next((o["name"] for k, o in book().items() if k != app[4:] and o["prefix"] == g["prefix"]), ""): raise Bad(f"{other} lives in the same Windows. Remove that one first")
        if p.is_symlink() or p.parent != HOME / "Games/Ararya" or p in Path(g["exe"]).parents: raise Bad("The game itself is in there. Move it out first, or delete that folder yourself")
        if run("gio", "trash", str(p)).returncode: raise Bad("It could not be moved to the trash")
    with edit() as b:
        b.pop(app[4:], None)
        # its launcher would bring it back
        if g.get("link") and (near := next((o for o in b.values() if o["prefix"] == g["prefix"]), None)): near["skip"] = sorted({*near.get("skip", []), g["link"]})
    if faces.there(g.get("icon")) and Path(g["icon"]).parent == faces.PICS: Path(g["icon"]).unlink(missing_ok=True)
    return {"done": True}
