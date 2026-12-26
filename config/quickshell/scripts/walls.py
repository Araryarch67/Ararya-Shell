#!/usr/bin/env python3
"""Wallpapers from github.com/JaKooLit/Wallpaper-Bank: catalog | thumbs (paths on stdin) | get PATH..."""
import concurrent.futures, gzip, hashlib, http.client, json, os, re, sys, threading, time, urllib.error, urllib.parse, urllib.request
from pathlib import Path

HOME = Path.home()
CACHE = Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache") / "ararya/walls"
TO = HOME / "Pictures/Wallpapers/Wallpaper-Bank"
REPO = "JaKooLit/Wallpaper-Bank"
API = os.environ.get("ARARYA_WALLS_API", "https://api.github.com")
RAW = os.environ.get("ARARYA_WALLS_RAW", "https://raw.githubusercontent.com")
FAST = os.environ.get("ARARYA_WALLS_FAST", "https://cdn.jsdelivr.net")      # a copy of GitHub that is much quicker in many countries
SMALL = os.environ.get("ARARYA_WALLS_SMALL", "https://wsrv.nl")        # makes small versions, so a preview is 20 kB and not 6 MB
KINDS = (".jpg", ".jpeg", ".png")


class Bad(Exception):
    pass


def ask(url):
    try:
        return urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "Ararya-Shell", "Accept-Encoding": "gzip"}), timeout=25)
    except urllib.error.HTTPError as e:
        raise Bad("GitHub wants a break. Try again in an hour" if e.code in (403, 429) else f"The server answered {e.code}")
    except OSError:
        raise Bad("No answer. Check the internet connection")


def body(r):
    data = r.read(60_000_000)
    return gzip.decompress(data) if r.headers.get("Content-Encoding") == "gzip" else data


def picture(b):
    return b[:3] == b"\xff\xd8\xff" or b[:8] == b"\x89PNG\r\n\x1a\n"


def spot(path):
    return TO / os.path.basename(path)


def catalog():
    f = CACHE / "catalog.json"
    try: known = json.loads(f.read_text())
    except (OSError, ValueError): f.unlink(missing_ok=True)            # cut off while it was written: fetch it again
    if f.exists() and time.time() - f.stat().st_mtime < 7 * 86400:
        rows = known
    else:
        try:
            tree = json.loads(body(ask(f"{API}/repos/{REPO}/git/trees/main?recursive=1")))["tree"]
        except (Bad, ValueError, KeyError):
            if not f.exists(): raise
            tree = None
        if tree is None: rows = known
        else:
            rows, seen = [], set()
            for x in tree:
                name = os.path.basename(x["path"])
                if x["type"] != "blob" or not name.lower().endswith(KINDS) or not x["path"].startswith("wallpapers/") or name in seen: continue
                seen.add(name)
                rows.append({"path": x["path"], "size": x["size"], "name": re.sub(r"[-_\s]+", " ", re.sub(r"(?<=[a-z])(?=[A-Z])", " ", Path(name).stem)).strip().capitalize()})
            rows.sort(key=lambda r: r["name"].lower())
            CACHE.mkdir(parents=True, exist_ok=True); new = f.with_suffix(".new"); new.write_text(json.dumps(rows)); new.replace(f)
    for r in rows: r["file"] = str(spot(r["path"])); r["have"] = os.path.exists(r["file"])
    return rows


def raw(path):
    return f"{RAW}/{REPO}/main/{urllib.parse.quote(path)}"


def sources(path):
    return [f"{FAST}/gh/{REPO}@main/{urllib.parse.quote(path)}", raw(path)]


def thumb(path):
    f = CACHE / "small" / (hashlib.sha1(path.encode()).hexdigest()[:20] + ".jpg")
    if not f.exists():
        with ask(f"{SMALL}/?" + urllib.parse.urlencode({"url": raw(path).split("://", 1)[1], "w": 480, "h": 270, "fit": "cover", "output": "jpg", "q": 78})) as r: data = body(r)
        if not picture(data): raise Bad("no preview")
        f.parent.mkdir(parents=True, exist_ok=True)
        tmp = f.with_suffix(f".{threading.get_ident()}"); tmp.write_bytes(data); tmp.replace(f)
    return str(f)


LOCK = threading.Lock()


def tell(**k):
    with LOCK: print(json.dumps(k), flush=True)


def thumbs():
    def one(path):
        try: tell(path=path, small=thumb(path))
        except Exception: tell(path=path, small="")
    with concurrent.futures.ThreadPoolExecutor(6) as pool:
        for line in sys.stdin:
            if line.strip(): pool.submit(one, line.strip())


def get(paths):
    known = {r["path"]: r for r in catalog()}
    want = [known[p] for p in paths if p in known and not known[p]["have"]]
    total, got, files, wrong = sum(r["size"] for r in want), [0], [], []
    if os.statvfs(HOME).f_bavail * os.statvfs(HOME).f_frsize < total + 500_000_000: raise Bad("Not enough free space")
    TO.mkdir(parents=True, exist_ok=True)
    def one(r):
        to = Path(r["file"]); part = to.with_name("." + to.name + ".part")
        why = ""
        for url in sources(r["path"]):
            mine = 0
            try:
                with ask(url) as web, open(part, "wb") as f:
                    while b := web.read1(131072):
                        if not mine and not picture(b): raise Bad("not a picture")
                        mine += len(b); f.write(b); got[0] += len(b)
                        tell(got=got[0], total=total)
                if part.stat().st_size != r["size"]: raise Bad("it arrived incomplete")
                part.replace(to); files.append(str(to)); return
            except (Bad, OSError, http.client.HTTPException) as e:
                part.unlink(missing_ok=True); got[0] -= mine; why = str(e) if isinstance(e, Bad) else "the connection broke off"
        wrong.append(f"{r['name']}: {why}")
    with concurrent.futures.ThreadPoolExecutor(3) as pool: list(pool.map(one, want))
    tell(done=True, files=files, error="; ".join(wrong[:3]))


if __name__ == "__main__":
    what, *a = sys.argv[1:] or ["catalog"]
    try:
        if what == "thumbs": thumbs()
        elif what == "get": get(a)
        else: print(json.dumps(catalog()))
    except (Bad, OSError) as e: print(json.dumps({"error": str(e), "done": True, "files": []}))
