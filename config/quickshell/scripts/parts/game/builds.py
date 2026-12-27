"""Builds of Proton: what is there, what can be fetched, and removing one."""
import concurrent.futures, contextlib, hashlib, json, os, re, shutil, signal, subprocess, sys, tempfile, time, urllib.request
from pathlib import Path
from . import library, overview, running, vdf, wine
from .base import Bad, BIG, CACHE, read, run, say, SOURCES, STEAM, TOOLS, write

def official(folder):
    """what Steam calls its own builds"""
    if m := re.match(r"Proton (\d+)\.(\d+)", folder): return "proton_" + (m[1] if int(m[1]) >= 7 else m[1] + m[2])
    return {"Proton - Experimental": "proton_experimental", "Proton Hotfix": "proton_hotfix"}.get(folder, "")

def installed(sizes=False):
    out = []
    for lib in library.libraries():
        for d in sorted((lib / "steamapps/common").glob("Proton*")):
            if (n := official(d.name)) and (d / "proton").exists(): out.append({"name": n, "title": d.name.replace(" - ", " "), "own": False, "path": str(d), "size": 0})
    for d in sorted(TOOLS.glob("*"), reverse=True) if TOOLS.is_dir() else []:
        if d.name.startswith(".") or not (d / "compatibilitytool.vdf").exists(): continue
        with contextlib.suppress(Bad):
            for k, v in vdf.dig(vdf.parse(read(d / "compatibilitytool.vdf")), "compatibilitytools", "compat_tools"):
                if not isinstance(v, list): continue
                try: mark = json.loads(read(d / ".ararya") or "{}")
                except ValueError: mark = {}
                out.append({"name": k, "title": vdf.value(v, "display_name", k), "own": True, "path": str(d), "size": library.weight(d) if sizes else 0, "source": mark.get("source", ""), "tag": mark.get("tag", "")})
    return out

def fetch(url, limit=20_000_000):
    if not url.startswith(("https://", "http://127.0.0.1:")): raise Bad("Not a safe address")
    try:
        with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "Ararya-Shell"}), timeout=25) as r: return r.read(limit)
    except urllib.error.HTTPError as e: raise Bad("Too many questions for now. Try again in an hour." if e.code in (403, 429) else f"The server answered {e.code}")
    except OSError: raise Bad("No answer. Check the internet connection")

def releases(source):
    out = []
    for r in json.loads(fetch(SOURCES[source]["url"])):
        files = {a["name"]: a for a in r.get("assets", [])}
        packs = [n for n in files if re.search(r"\.tar\.(gz|xz|zst)$", n) and not re.search(r"arm64|aarch64|x86_64_v\d|llvm", n)]
        for n in packs[:1]:
            stem = re.sub(r"\.tar\.\w+$", "", n)
            check = next((files[c]["browser_download_url"] for c in (stem + ".sha512sum", n + ".sha512sum", n + ".sha512") if c in files), "")
            if check: out.append({"source": source, "tag": r["tag_name"], "date": r["published_at"], "size": files[n]["size"], "file": n, "url": files[n]["browser_download_url"], "check": check, "test": bool(r.get("prerelease"))})
    return ([x for x in out if not x["test"]] or out)[:8]

def catalog(fresh=False):
    f = CACHE / "releases.json"
    try: old = json.loads(f.read_text())
    except (OSError, ValueError): old = {}
    errors = {}
    ask = list(SOURCES) if fresh or not old or time.time() - f.stat().st_mtime > 3600 else [s for s in SOURCES if not old.get(s)]
    if ask:
        def one(s):
            try: return s, releases(s)
            except (Bad, ValueError, KeyError, TypeError) as e: errors[s] = str(e) if isinstance(e, Bad) else "The list could not be read"; return s, old.get(s, [])
        with concurrent.futures.ThreadPoolExecutor(3) as pool: old = {**old, **dict(pool.map(one, ask))}
        if not any(old.values()): raise Bad(next(iter(errors.values()), "Nothing found"))
        if len(errors) < len(ask): write(f, json.dumps(old))
    mine = installed()
    for rows in old.values():
        for r in rows: r["have"] = next((t["name"] for t in mine if t["own"] and (t["tag"] == r["tag"] or os.path.basename(t["path"]) in (r["tag"], re.sub(r"\.tar\.\w+$", "", r["file"])))), "")
    return {"sources": [{"id": k, "name": v["name"], "note": v["note"], "why": errors.get(k, ""), "rows": old.get(k, [])} for k, v in SOURCES.items()]}

def get(source, tag):
    r = next((x for s in catalog()["sources"] if s["id"] == source for x in s["rows"] if x["tag"] == tag), None)
    if not r: raise Bad("This version is gone. Refresh the list.")
    if r["have"]: raise Bad("Already installed")
    if not r["url"].startswith(("https://", "http://127.0.0.1:")) or r["size"] > BIG: raise Bad("Not a safe download")
    if not (STEAM / "config").is_dir(): raise Bad("Start Steam once first")
    TOOLS.mkdir(parents=True, exist_ok=True)
    if shutil.disk_usage(TOOLS).free < r["size"] * 6: raise Bad("Not enough space on the disk")
    for d in TOOLS.glob(".ararya-*"):       # left by a computer that went off
        if time.time() - d.stat().st_mtime > 86400: shutil.rmtree(d, ignore_errors=True)
    room = Path(tempfile.mkdtemp(prefix=".ararya-", dir=TOOLS)); tar = None
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))
    try:
        want = re.search(rb"\b[0-9a-fA-F]{128}\b", fetch(r["check"], 10_000))
        if not want: raise Bad("The checksum is missing, so this was not installed")
        pack, sha, n, shown, t0 = room / "pack", hashlib.sha512(), 0, 0.0, time.time()
        try:
            with urllib.request.urlopen(urllib.request.Request(r["url"], headers={"User-Agent": "Ararya-Shell"}), timeout=30) as web, open(pack, "wb") as out:
                while b := web.read(1 << 18):
                    out.write(b); sha.update(b); n += len(b)
                    if n > r["size"] + 1000: raise Bad("The file is larger than it should be")
                    if time.time() - shown > 0.4: shown = time.time(); say(step="load", part=n / r["size"], speed=n / max(0.1, shown - t0))
        except OSError: raise Bad("The download stopped. Check the internet connection")
        if sha.hexdigest() != want[0].decode().lower(): raise Bad("The file does not match its checksum, so it was not installed")
        say(step="open")
        (room / "in").mkdir()
        tar = subprocess.Popen(["tar", "-xf", str(pack), "-C", str(room / "in"), "--no-same-owner"], stdin=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if tar.wait(): raise Bad("The file could not be unpacked")
        pack.unlink()
        inside = list((room / "in").iterdir())
        if len(inside) != 1 or inside[0].is_symlink() or not (inside[0] / "compatibilitytool.vdf").exists() or not (inside[0] / "proton").exists(): raise Bad("This is not a build of Proton")
        home = inside[0]
        if (TOOLS / home.name).exists(): raise Bad("Already installed")
        # every new Windows folder is copied from this one
        for f in (home / "files/share/default_pfx/user.reg", home / "dist/share/default_pfx/user.reg"):
            if f.is_file() and not f.is_symlink():
                with contextlib.suppress(Bad): wine.dress(f, True, round(library.scale() * 96))
        (home / ".ararya").write_text(json.dumps({"source": source, "tag": tag}))
        home.rename(TOOLS / home.name)
    finally:
        if tar and tar.poll() is None: tar.kill(); tar.wait()
        shutil.rmtree(room, ignore_errors=True)
    return {"done": True, "name": home.name, "steam": running.busy()[0]}

def drop(name):
    t = next((x for x in installed() if x["own"] and x["name"] == name), None)
    if not t or Path(t["path"]).parent != TOOLS: raise Bad("Not installed here")
    s = overview.state(); used = [g["name"] for g in s["games"] if g["tool"] == name]
    if used or s["default"] == name: raise Bad(f"{used[0] if used else 'Every other game'} uses it. Choose another one there first.")
    if run("gio", "trash", t["path"]).returncode: raise Bad("It could not be moved to the trash")
    return {"done": True}
