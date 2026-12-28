#!/usr/bin/env python3
"""Fonts for Ararya Fonts: list | install FILE... | choose | remove FAMILY | catalog | get FAMILY | peeks | nerd | patched NAME | default ROLE FAMILY | defaults"""
import concurrent.futures, gzip, hashlib, io, json, os, re, shutil, struct, subprocess, sys, tarfile, tempfile, threading, time, urllib.parse, urllib.request, zipfile
from pathlib import Path

HOME = Path.home()
DATA = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share")
CONF = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
CACHE = Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache") / "ararya/fonts"
OWN = [DATA / "fonts", HOME / ".fonts"]
MINE = DATA / "fonts/ararya"
KINDS = (".ttf", ".otf", ".ttc", ".otc")
WEB = os.environ.get("ARARYA_FONTS_WEB", "https://fonts.google.com")
CSS = os.environ.get("ARARYA_FONTS_CSS", "https://fonts.googleapis.com")
BIG = 80_000_000        # no font file is larger


class Bad(Exception):
    pass


def run(*a, **k):
    return subprocess.run(a, capture_output=True, text=True, stdin=subprocess.DEVNULL, **k)


def fetch(url, limit=BIG, tries=2):
    if not url.startswith(("https://", "http://127.0.0.1:")):
        raise Bad("Not a safe address")
    for n in range(tries):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "Ararya-Shell", "Accept-Encoding": "gzip"}), timeout=25) as r:
                data = r.read(limit + 1)
                if len(data) > limit:
                    raise Bad("The file is too large")
                return gzip.decompress(data) if r.headers.get("Content-Encoding") == "gzip" else data
        except urllib.error.HTTPError as e:
            raise Bad(("Not found on " if e.code in (400, 404) else f"{e.code} from ") + ("Google Fonts" if "google" in url else "GitHub" if "github" in url else "the website"))
        except OSError:
            if n + 1 == tries:
                raise Bad("No answer. Check the internet connection")


# ---- font files
def tables(data):
    at = struct.unpack(">I", data[12:16])[0] if data[:4] == b"ttcf" else 0
    n = struct.unpack(">H", data[at + 4:at + 6])[0]
    return {data[at + 12 + i * 16:at + 16 + i * 16].decode("latin1"): struct.unpack(">II", data[at + 20 + i * 16:at + 28 + i * 16]) for i in range(n)}


def look(path):
    """serif | sans | hand | symbol, from the numbers its maker put in the file"""
    try:
        with open(path, "rb") as f:
            head = f.read(65536)
            off, size = tables(head)["OS/2"]
            f.seek(off); os2 = f.read(min(size, 78))
        klass, pan = os2[30], os2[32:42]
        if klass == 12 or pan[0] == 5: return "symbol"
        if klass == 10 or pan[0] == 3: return "hand"
        if 1 <= klass <= 7 or pan[0] == 2 and 2 <= pan[1] <= 10: return "serif"
        return "sans"
    except (OSError, KeyError, struct.error, IndexError, UnicodeDecodeError):
        return "sans"


def renamed(data, family):
    """the same font under another name, so a preview with four letters never hides the real one"""
    t = {k: data[o:o + n] for k, (o, n) in tables(data).items()}
    text = family.encode("utf-16-be")
    ids = [1, 4, 6, 16]
    t["name"] = struct.pack(">HHH", 0, len(ids), 6 + 12 * len(ids)) + b"".join(struct.pack(">HHHHHH", 3, 1, 0x409, i, len(text), 0) for i in ids) + text
    out, body, at = [data[:4] + struct.pack(">HHHH", len(t), 0, 0, 0)], b"", 12 + 16 * len(t)
    for k in sorted(t):
        out.append(k.encode("latin1") + struct.pack(">III", 0, at + len(body), len(t[k])))
        body += t[k] + b"\0" * (-len(t[k]) % 4)
    return b"".join(out) + body


def check(path):
    r = run("fc-scan", "-f", "%{family[0]}\n", str(path))
    names = [x for x in r.stdout.splitlines() if x.strip()]
    if not names:
        raise Bad(f"{Path(path).name} is not a font")
    return names[0]


def packages(files):
    out = {}
    files = [f for f in files if f.startswith("/usr/")]
    for i in range(0, len(files), 400):
        for line in run("pacman", "-Qo", *files[i:i + 400], env={**os.environ, "LC_ALL": "C"}).stdout.splitlines():
            m = re.match(r"(.+) is owned by (\S+) ", line)
            if m:
                out[m[1]] = m[2]
    return out


def listing():
    sep = "\x1f"
    rows = run("fc-list", "-f", sep.join(("%{family[0]}", "%{style[0]}", "%{file}", "%{spacing}", "%{weight}", "%{slant}", "%{variable}", "%{color}", "%{fontversion}")) + "\n").stdout.splitlines()
    fam = {}
    for row in rows:
        f = row.split(sep)
        if len(f) < 9 or not f[0] or f[0].startswith("."):
            continue
        e = fam.setdefault(f[0], {"family": f[0], "styles": {}, "files": [], "mono": False, "variable": False, "color": False})
        if f[6] == "True": e["variable"] = True
        elif f[1]: e["styles"].setdefault(f[1], [float(f[4].split()[0].strip("[")) if re.match(r"[\d.]", f[4]) else 80, int(f[5] or 0)])
        if f[2] not in e["files"]: e["files"].append(f[2])
        e["mono"] |= f[3] in ("100", "90", "110")
        e["color"] |= f[7] == "True"
    owner = packages(sorted({x for e in fam.values() for x in e["files"]}))
    out = []
    for e in fam.values():
        own = any(Path(x).is_relative_to(d) for x in e["files"] for d in OWN)
        packs = sorted({owner[x] for x in e["files"] if x in owner})
        name = e["family"]
        kind = "emoji" if e["color"] or "Emoji" in name else "mono" if e["mono"] or re.search(r"\bMono\b|Nerd Font|\bCode\b", name) else "sans" if re.search(r"\bSans\b", name) else "serif" if re.search(r"\bSerif\b", name) else look(e["files"][0])
        size = sum(os.path.getsize(x) for x in e["files"] if os.path.exists(x))
        out.append({"family": name, "styles": [k for k, _ in sorted(e["styles"].items(), key=lambda s: (s[1][1], s[1][0]))], "files": sorted(e["files"]), "kind": kind,
                    "nerd": "Nerd Font" in name or name.endswith((" NF", " NFM", " NFP")), "variable": e["variable"], "own": own, "packs": packs, "size": size})
    return sorted(out, key=lambda e: e["family"].lower())


def refresh():
    if MINE.is_dir(): run("fc-cache", "-f", str(MINE))        # two new ones within a second look like one to it
    run("fc-cache", str(DATA / "fonts"))


def place(files, folder):
    """checked files into our folder; returns the families"""
    names, to = [], None
    good = []
    for f in files:
        try: good.append((f, check(f)))
        except Bad:
            if len(files) == 1: raise
    if not good:
        raise Bad("No fonts in there")
    for f, family in good:
        to = MINE / (folder or re.sub(r"[^\w -]", "", family).strip() or "Font")
        to.mkdir(parents=True, exist_ok=True); at = to / Path(f).name; n = 2; new = Path(f).read_bytes()
        while at.exists() and at.read_bytes() != new and check(at) != family: at = to / f"{Path(f).stem}-{n}{Path(f).suffix}"; n += 1
        part_ = at.with_name("." + at.name + ".new"); part_.write_bytes(new); part_.replace(at)       # never half a font
        if family not in names: names.append(family)
    return names


def install(paths):
    names = []
    for p in map(Path, paths):
        if p.is_dir():
            files = [f for f in sorted(p.rglob("*")) if f.suffix.lower() in KINDS][:400]
            names += place(files, "") if files else []
        elif p.suffix.lower() == ".zip" or not p.suffix and zipfile.is_zipfile(p):
            with tempfile.TemporaryDirectory() as tmp, zipfile.ZipFile(p) as z:
                files, total = [], 0
                for n, i in enumerate(z.infolist()):
                    name = os.path.basename(i.filename)
                    if not name.lower().endswith(KINDS) or name.startswith("._"): continue
                    total += i.file_size
                    if i.file_size > BIG or total > 1_500_000_000 or len(files) > 800: raise Bad("This archive is too large for fonts")
                    f = Path(tmp) / str(n) / name; f.parent.mkdir()
                    f.write_bytes(z.read(i)); files.append(f)
                if not files: raise Bad(f"No fonts in {p.name}")
                names += place(files, "")
        elif p.suffix.lower() in KINDS: names += place([p], "")
        else: raise Bad(f"{p.name} is packed. Unpack it first, then drop the folder here" if re.search(r"(?i)\.(7z|rar|tar|t?[gx]z|bz2|zst)$", p.name) else f"{p.name} is made for web pages. Look for the ttf or otf of it" if re.search(r"(?i)\.(woff2?|eot)$", p.name) else f"{p.name} is not a font. Use ttf, otf, ttc or a zip with them")
    if not names: raise Bad("No fonts in there")
    refresh()
    return {"families": sorted(set(names))}


def remove(family):
    e = next((x for x in listing() if x["family"] == family), None)
    if not e: raise Bad("It is already gone")
    files = [f for f in e["files"] if any(Path(f).is_relative_to(d) for d in OWN)]
    if not files: raise Bad("It came with a package")
    others = sorted({o["family"] for o in listing() if o["family"] != family and set(o["files"]) & set(files)})
    r = run("gio", "trash", *files)
    if r.returncode: raise Bad(r.stderr.strip() or "Could not move it to the trash")
    for d in {Path(f).parent for f in files}:
        if d != DATA / "fonts" and d.is_relative_to(MINE) and d != MINE and not any(d.iterdir()): d.rmdir()
    for role, name in chosen().items():
        if name == family: default(role, "")          # apps go back to the usual one
    refresh()
    return {"families": [family, *others]}


# ---- Google Fonts
def catalog():
    f = CACHE / "catalog.json"
    if f.exists() and time.time() - f.stat().st_mtime < 7 * 86400:
        return json.loads(f.read_text())
    try:
        d = json.loads(fetch(WEB + "/metadata/fonts"))
    except (Bad, ValueError):
        if f.exists(): return json.loads(f.read_text())
        raise
    kinds = {"Sans Serif": "sans", "Serif": "serif", "Monospace": "mono", "Handwriting": "hand", "Display": "display"}
    out = [{"family": x["family"], "kind": kinds.get(x["category"], "sans"), "styles": len(x["fonts"]), "variable": bool(x["axes"]), "size": x["size"], "by": ", ".join(x["designers"][:2])}
           for x in sorted(d["familyMetadataList"], key=lambda x: x["popularity"]) if x.get("isOpenSource", True)]
    CACHE.mkdir(parents=True, exist_ok=True)
    f.write_text(json.dumps(out))
    return out


def get(family):
    text = fetch(WEB + "/download/list?family=" + urllib.parse.quote(family)).decode()
    refs = json.loads(text[text.index("{"):])["manifest"]["fileRefs"]
    refs = [r for r in refs if r["filename"].lower().endswith(KINDS)]
    # variable fonts hold every weight in one file
    whole = [r for r in refs if not r["filename"].startswith("static/")]
    refs = whole or refs
    if not refs: raise Bad("Google Fonts has no files for it")
    with tempfile.TemporaryDirectory() as tmp:
        def one(r):
            f = Path(tmp) / os.path.basename(r["filename"]); f.write_bytes(fetch(r["url"])); return f
        with concurrent.futures.ThreadPoolExecutor(4) as pool:
            files = list(pool.map(one, refs))
        names = place(files, re.sub(r"[^\w -]", "", family))
    refresh()
    return {"families": names}


def peek(family):
    """the letters of its own name, a few kB"""
    f = CACHE / "peek" / (hashlib.sha1(family.encode()).hexdigest()[:16] + ".ttf")
    name = "peek " + family
    if not f.exists():
        css = fetch(CSS + "/css2?" + urllib.parse.urlencode({"family": family, "text": family})).decode()
        m = re.search(r"url\(([^)]+)\)", css)
        if not m: raise Bad("no preview")
        f.parent.mkdir(parents=True, exist_ok=True)
        tmp = f.with_suffix(f".{threading.get_ident()}")
        tmp.write_bytes(renamed(fetch(m[1], 3_000_000), name)); tmp.replace(f)
    return {"family": family, "path": str(f), "name": name}


def peeks():
    lock = threading.Lock()
    def one(family):
        try: r = peek(family)
        except Exception: r = {"family": family, "path": ""}
        with lock: print(json.dumps(r), flush=True)
    with concurrent.futures.ThreadPoolExecutor(6) as pool:
        for line in sys.stdin:
            if line.strip(): pool.submit(one, line.strip())


# ---- fonts with icons, from the Arch repositories, or from their makers on another distribution
NERD = os.environ.get("ARARYA_NERD_WEB", "https://github.com/ryanoasis/nerd-fonts/releases/latest/download")
NERDS = os.environ.get("ARARYA_NERD_LIST", "https://raw.githubusercontent.com/ryanoasis/nerd-fonts/master/bin/scripts/lib/fonts.json")


def makers():
    f = CACHE / "nerd.json"
    if not f.exists() or time.time() - f.stat().st_mtime > 7 * 86400:
        try: new = [{"family": x["unpatchedName"], "file": x["folderName"], "note": x["description"]} for x in json.loads(fetch(NERDS))["fonts"] if "Symbols" not in x["folderName"]]
        except (Bad, ValueError, KeyError):
            if not f.exists(): raise
        else: CACHE.mkdir(parents=True, exist_ok=True); f.write_text(json.dumps(new))
    return [{**x, "have": (MINE / f"Nerd {x['file']}").is_dir()} for x in sorted(json.loads(f.read_text()), key=lambda x: x["family"].lower())]


def patched(name):
    if not re.fullmatch(r"[\w-]+", name): raise Bad("Not a font")
    with tempfile.TemporaryDirectory() as tmp, tarfile.open(fileobj=io.BytesIO(fetch(f"{NERD}/{name}.tar.xz", 400_000_000)), mode="r:xz") as t:
        files, total = [], 0
        for m in t:
            at = os.path.basename(m.name); total += m.size
            if total > 1_500_000_000 or m.size > BIG: raise Bad("This archive is too large for fonts")
            if m.isreg() and at.lower().endswith(KINDS) and not at.startswith("."): (Path(tmp) / at).write_bytes(t.extractfile(m).read()); files.append(Path(tmp) / at)
        # each comes three times, with icons of another width. The usual one is enough
        names = place([f for f in files if "NerdFont-" in f.name] or files, f"Nerd {name}")
    refresh()
    return {"families": names}


def nerd():
    if not Path("/etc/pacman.conf").exists() or "ARARYA_NERD_WEB" in os.environ: return makers()
    have = set(run("pacman", "-Qq").stdout.split())
    names = [x for x in run("pacman", "-Slq", "extra").stdout.split() if re.fullmatch(r"(ttf|otf)-[\w-]*nerd[\w-]*", x) and "symbols" not in x]
    out = []
    for block in (run("pacman", "-Si", *names, env={**os.environ, "LC_ALL": "C"}).stdout if names else "").split("\n\n"):
        v = dict(re.findall(r"^(\w[\w ]*?) *: (.*)$", block, re.M))
        if "Name" not in v: continue
        n, unit = v.get("Download Size", "0 B").split()
        nice = re.sub(r"^(Patched font | *)|( from nerd fonts library| from the nerd fonts library)$", "", v.get("Description", ""), flags=re.I)
        out.append({"pack": v["Name"], "family": nice if 0 < len(nice) < 34 else re.sub(r"^(ttf|otf)-|-nerd\w*", "", v["Name"]).title(), "size": float(n) * {"B": 1, "KiB": 1024, "MiB": 1048576, "GiB": 1 << 30}.get(unit, 1), "have": v["Name"] in have})
    return sorted(out, key=lambda x: x["family"].lower())


# ---- what apps use when they ask for "sans", "serif" or "monospace"
ROLES = {"sans": ("sans-serif", ["font-name"]), "serif": ("serif", ["document-font-name"]), "mono": ("monospace", ["monospace-font-name"])}


def rules():
    return CONF / "fontconfig/conf.d/45-ararya.conf"


def chosen():
    try: return dict(re.findall(r"<!-- (\w+): (.*?) -->", rules().read_text()))
    except OSError: return {}


def default(role, family):
    from xml.sax.saxutils import escape
    if role not in ROLES: raise Bad("Unknown use")
    now = chosen()
    if family: now[role] = family
    else: now.pop(role, None)
    f = rules()
    if any("--" in v for v in now.values()): raise Bad("This name cannot be used")
    if now:
        f.parent.mkdir(parents=True, exist_ok=True)
        rows = "".join(f'  <!-- {r}: {v} -->\n  <match target="pattern"><test name="family"><string>{ROLES[r][0]}</string></test><edit name="family" mode="prepend" binding="strong"><string>{escape(v)}</string></edit></match>\n' for r, v in sorted(now.items()))
        f.write_text(f'<?xml version="1.0"?>\n<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">\n<!-- Written by Ararya Fonts -->\n<fontconfig>\n{rows}</fontconfig>\n')
    elif f.exists(): f.unlink()
    for key in ROLES[role][1]:
        if family:
            size = re.search(r"([\d.]+)'?$", run("gsettings", "get", "org.gnome.desktop.interface", key).stdout.strip())
            run("gsettings", "set", "org.gnome.desktop.interface", key, f"{family} {size[1] if size else 11}")
        else: run("gsettings", "reset", "org.gnome.desktop.interface", key)
    refresh()
    return defaults()


def defaults():
    mine = chosen()
    return {r: {"family": run("fc-match", "-f", "%{family[0]}", ROLES[r][0]).stdout, "own": r in mine} for r in ROLES}


def choose():
    """the file window of the system"""
    import gi
    from gi.repository import Gio, GLib
    bus = Gio.bus_get_sync(Gio.BusType.SESSION)
    token = "ararya" + str(os.getpid())
    path = f"/org/freedesktop/portal/desktop/request/{bus.get_unique_name()[1:].replace('.', '_')}/{token}"
    loop, got = GLib.MainLoop(), []
    def done(*a):
        code, res = a[5].unpack()
        if code == 0: got.extend(res.get("uris", []))
        loop.quit()
    bus.signal_subscribe(None, "org.freedesktop.portal.Request", "Response", path, None, 0, done)
    kinds = [("Fonts", [(0, "*" + k) for k in (*KINDS, ".zip", *(x.upper() for x in KINDS))])]
    bus.call_sync("org.freedesktop.portal.Desktop", "/org/freedesktop/portal/desktop", "org.freedesktop.portal.FileChooser", "OpenFile",
                  GLib.Variant("(ssa{sv})", ("", "Choose fonts", {"handle_token": GLib.Variant("s", token), "multiple": GLib.Variant("b", True), "accept_label": GLib.Variant("s", "Install"), "filters": GLib.Variant("a(sa(us))", kinds)})), None, 0, -1, None)
    loop.run()
    files = [urllib.parse.unquote(u[7:]) for u in got if u.startswith("file://")]
    return install(files) if files else {"families": []}


def main():
    what, *a = sys.argv[1:] or ["list"]
    try:
        if what == "peeks": return peeks()
        r = {"list": listing, "install": lambda: install(a), "choose": choose, "remove": lambda: remove(a[0]), "catalog": catalog, "get": lambda: get(a[0]), "nerd": nerd, "patched": lambda: patched(a[0]),
             "default": lambda: default(a[0], a[1] if len(a) > 1 else ""), "defaults": defaults}[what]()
    except (Bad, OSError, ValueError, KeyError, zipfile.BadZipFile, tarfile.TarError) as e:
        r = {"error": str(e) if isinstance(e, Bad) else f"That did not work: {e}"}
    print(json.dumps(r))


if __name__ == "__main__":
    main()
