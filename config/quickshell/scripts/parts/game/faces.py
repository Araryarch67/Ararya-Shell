"""Names and pictures you chose, for games of every shop."""
import contextlib, json, os, re, struct, subprocess, time
from pathlib import Path
import peek
from . import shelf
from .base import Bad, CONF, PICS, write

TABLE = CONF / "ararya/game-faces.json"          # games you added keep theirs in games.json
KINDS = (".png", ".jpg", ".jpeg", ".webp")

def icon(f):
    """the largest picture in a .ico or a Windows program, as PNG"""
    with contextlib.suppress(OSError, ValueError, IndexError, KeyError, struct.error):
        if f.suffix.lower() == ".exe": return peek.windows(f)["icon"]
        b = f.read_bytes(); rows = [struct.unpack_from("<4B2H2I", b, 6 + 16 * i) for i in range(struct.unpack_from("<H", b, 4)[0])]
        r = max(rows, key=lambda r: (r[0] or 256, r[5])); one = b[r[7]:r[7] + r[6]]
        return one if one[:4] == b"\x89PNG" else peek.bitmap(one)
    return b""

def redrawn(b, to):
    """a picture as "png" or "mjpeg" (JPEG), at most 1080 high: Qt reads WebP only with an extra package"""
    with contextlib.suppress(OSError, subprocess.SubprocessError):
        return subprocess.run(["ffmpeg", "-v", "error", "-i", "pipe:0", "-frames:v", "1", "-vf", "scale=-2:'min(1080,ih)'", "-q:v", "3", "-c:v", to, "-f", "image2pipe", "pipe:1"], input=b, capture_output=True, timeout=20).stdout
    return b""

def keep(app, png):
    """our own copy. The time is in its name, because the window remembers pictures by name"""
    if png[:4] != b"\x89PNG": return ""
    stem = re.sub(r"[^\w-]+", "-", app); PICS.mkdir(parents=True, exist_ok=True)
    for old in PICS.glob(f"{stem}.*.png"): old.unlink(missing_ok=True)
    f = PICS / f"{stem}.{time.time_ns()}.png"; f.write_bytes(png); return str(f)

def picture(app, v):
    f = Path(v)
    if not v: return ""
    if f.is_absolute() and f.is_file():
        if f.suffix.lower() == ".webp": return keep(app, redrawn(f.read_bytes(), "png")) or v
        if f.suffix.lower() in KINDS: return v
        if f.suffix.lower() in (".ico", ".exe") and (kept := keep(app, icon(f))): return kept
    raise Bad("That picture can not be used")

def there(f): return f if f and os.path.isfile(f) else ""

def dress(games):
    """puts them on. What the shop says stays known, to go back to it"""
    for k, f in shelf.table(TABLE).items():
        g = games.get(k)
        if not g or not isinstance(f, dict): continue
        if f.get("name"): g["given"], g["name"] = g["name"], str(f["name"])
        if there(f.get("cover")): g["cover"], g["mine"] = f["cover"], True
    return games

def change(app, new):
    """name, picture, and for a game you added also its program"""
    own = app[:4] == "own:"
    if not own and not re.fullmatch(r"\d+|(heroic|lutris|ps):[\w:.-]+", app): raise Bad("Unknown game")
    if own and app[4:] not in shelf.book(): raise Bad("Unknown game")
    if set(new) - {"name", "cover", *(["exe"] if own else [])}: raise Bad("That cannot be set")
    if "name" in new:
        new["name"] = " ".join(str(new["name"]).split())[:80]
        if own and not new["name"]: raise Bad("It needs a name")
    if "cover" in new: new["cover"] = picture(app, str(new["cover"]))
    if own:
        if "exe" in new: shelf.move(app[4:], new.pop("exe"))
        with shelf.edit() as b: b[app[4:]].update(new)
        return {"done": True}
    with shelf.alone(TABLE):
        t = shelf.table(TABLE); one = {k: v for k, v in {**(t.get(app) or {}), **new}.items() if v}
        t.pop(app, None)
        if one: t[app] = one
        write(TABLE, json.dumps(t, indent=1, ensure_ascii=False))
    return {"done": True}
