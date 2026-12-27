"""The pictures of HoYoPlay for its games: the launcher keeps them in the store of its browser, together with the list that says whose they are. Nothing is fetched."""
import contextlib, gzip, hashlib, json, re, struct, time
from pathlib import Path
from . import faces, hoyoplay, shelf
from .base import PICS, write

SIZES = {1: 36, 2: 256, 3: 1024, 4: 4096}          # of the blocks in data_0 to data_3
WAIT = 600

class Store:
    """a cache of Chromium: pages by their address. Rows are in data_1, what is larger than 16 KB in a file of its own"""
    def __init__(s, folder):
        s.folder = folder; s.data = [(folder / f"data_{i}").read_bytes() for i in range(4)]; s.rows = {}; b = s.data[1]
        for o in range(8192, len(b) - 255, 256):
            n, far = struct.unpack_from("<iI", b, o + 32)
            if not 10 < n < 4000: continue
            with contextlib.suppress(OSError, IndexError, struct.error):
                key = s.at(far, n) if far else b[o + 96:o + 96 + n]          # a long one goes on in the next rows
                url = key.decode("utf-8", "ignore").split(" ")[-1]; url = url[url.find("https://"):]
                if url.startswith("https://"): s.rows[url] = (struct.unpack_from("<I", b, o + 60)[0], struct.unpack_from("<i", b, o + 44)[0])
    def at(s, where, n):
        kind = where >> 28 & 7
        if not where >> 31 or not 0 < n < 40_000_000: return b""
        if kind == 0: return (s.folder / f"f_{where & 0xfffffff:06x}").read_bytes()[:n]
        o = 8192 + (where & 0xffff) * SIZES[kind]; return s.data[where >> 16 & 0xff][o:o + n]
    def page(s, url):
        if url not in s.rows: return b""
        b = s.at(*s.rows[url]); return gzip.decompress(b) if b[:2] == b"\x1f\x8b" else b

def stores(at):
    for folder in at.glob("users/*/AppData/Roaming/*/HYP/*/fedata/Cache/Cache_Data"):
        with contextlib.suppress(OSError, IndexError, struct.error): yield Store(folder)

def offered(at):
    """the newest version of the launcher that is offered"""
    return max((hoyoplay.offer(s) for s in stores(at)), key=lambda o: hoyoplay.order(o.get("version", "0")), default={})

def pictures(at, wanted):
    """{game: {"cover": file, "logo": file}} of the wanted games, as copies of ours. Without one, the first that has a picture"""
    out = {}
    for store in stores(at):
        with contextlib.suppress(OSError, ValueError, KeyError, TypeError, IndexError, EOFError, struct.error):
            PICS.mkdir(parents=True, exist_ok=True)
            for url in [u for u in store.rows if "/getGames?" in u]:
                for g in json.loads(store.page(url))["data"]["games"]:
                    if not re.fullmatch(r"\w+", g["biz"]) or g["biz"] not in (wanted or out or {g["biz"]}): continue
                    for ours, theirs in (("cover", "background"), ("logo", "logo")):
                        link = (g["display"].get(theirs) or {}).get("url") or ""; b = store.page(link) if link else b""
                        ext = ".png" if ours == "logo" else ".jpg"
                        if not b: continue
                        f = PICS / f"hoyo-{g['biz']}-{ours}-{hashlib.sha1(link.encode()).hexdigest()[:10]}{ext}"
                        if not f.exists():
                            b = faces.redrawn(b, "png" if ours == "logo" else "mjpeg")
                            if not b: continue
                            f.write_bytes(b)
                            for old in PICS.glob(f"hoyo-{g['biz']}-{ours}-*"):
                                if old != f: old.unlink(missing_ok=True)
                        out.setdefault(g["biz"], {})[ours] = str(f)
    return out

def good(p): return bool(p) and Path(p).is_file()

def paint(games, homes):
    """puts them on the games of HoYoPlay that have no picture of yours, and one behind the launcher. Answers {launcher: {version, new}}"""
    book = PICS / "hoyo.json"; out = {}
    for prefix, (name, app) in homes.items():
        if name != "HoYoPlay" or app not in games: continue
        mine = {g["id"]: m[1] for g in sorted(games.values(), key=lambda g: -g["played"]) if g.get("from") == name and g["prefix"] == prefix and (m := re.search(r"--game=(\w+)", g["options"]))}
        at = Path(prefix) / "drive_c"; exe = Path(games[app]["exe"]); known = shelf.table(book); all_ = known.get("all", {}); age = time.time() - known.get("time", 0)
        stamp = exe.stat().st_mtime_ns if exe.exists() else 0
        if age > WAIT or stamp != known.get("stamp") or age > 30 and (any(not good(all_.get(b, {}).get("cover")) for b in mine.values()) or not all_ and not mine):
            known = {"time": int(time.time()), "stamp": stamp, "version": hoyoplay.version(exe.parent), "offer": offered(at).get("version", ""), "all": {**all_, **pictures(at, set(mine.values()))}}
            write(book, json.dumps(known)); all_ = known["all"]
        for i, biz in mine.items():
            p = all_.get(biz, {})
            if not good(p.get("cover")): continue
            games[i]["hero"] = p["cover"]
            if not games[i].get("mine"): games[i] |= {"cover": p["cover"], "logo": p["logo"] if good(p.get("logo")) else ""}
        games[app]["hero"] = next((p for b in (*mine.values(), *all_) if good(p := all_.get(b, {}).get("cover"))), "")
        v, new = known.get("version", ""), known.get("offer", "")
        out[app] = {"version": v, "new": new if new and v and hoyoplay.order(new) > hoyoplay.order(v) else ""}
    return out
