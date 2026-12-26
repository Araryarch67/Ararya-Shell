"""What is inside a Windows program, an Android app or a macOS disk image, without starting it (used by runner.py): name, maker, picture, processor."""
import contextlib, plistlib, re, struct, subprocess, tempfile, zipfile, zlib
from pathlib import Path


def png(w, h, rgba):
    chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">2I5B", w, h, 8, 6, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(b"".join(b"\0" + rgba[y * w * 4:(y + 1) * w * 4] for y in range(h)), 6)) + chunk(b"IEND", b"")


def bitmap(b):
    """an icon the old way, a BMP without its header, as PNG"""
    size, w, h, _, bits, packed = struct.unpack_from("<IiiHHI", b); h //= 2
    if not (0 < w <= 512 and 0 < h <= 512) or packed or bits not in (1, 4, 8, 24, 32): raise ValueError
    n = struct.unpack_from("<I", b, 32)[0] or (1 << bits if bits <= 8 else 0); colors = b[size:size + n * 4]; at = size + n * 4
    row, mask = (w * bits + 31) // 32 * 4, (w + 31) // 32 * 4; hide = at + row * h; out = bytearray(w * h * 4); clear = True
    for y in range(h):
        r = at + (h - 1 - y) * row; m = hide + (h - 1 - y) * mask
        for x in range(w):
            if bits >= 24: p = b[r + x * bits // 8:r + x * bits // 8 + 4]; c = p[:3]; a = p[3] if bits == 32 else 255
            else: v = b[r + x * bits // 8] >> (8 - bits - x * bits % 8) & (1 << bits) - 1; c = colors[v * 4:v * 4 + 3]; a = 255
            if bits < 32 and m + x // 8 < len(b) and b[m + x // 8] >> (7 - x % 8) & 1: a = 0
            clear &= a == 0; i = (y * w + x) * 4; out[i:i + 4] = bytes((c[2], c[1], c[0], a))
    if clear: out[3::4] = b"\xff" * (w * h)
    return png(w, h, bytes(out))


# ---- Windows
class Exe:
    CHIPS = {0x14c: "x86", 0x8664: "x64", 0xaa64: "arm64", 0x1c0: "arm", 0x1c4: "arm"}
    def __init__(s, f):
        s.f = f; top = s.at(0, 64)
        if top[:2] != b"MZ": raise ValueError("not a program")
        pe = struct.unpack_from("<I", top, 60)[0]; h = s.at(pe, 24)
        if h[:4] != b"PE\0\0": s.chip = "dos"; s.parts = []; s.dirs = []; return
        s.chip = s.CHIPS.get(struct.unpack_from("<H", h, 4)[0], "other"); n, size = struct.unpack_from("<H", h, 6)[0], struct.unpack_from("<H", h, 20)[0]
        o = s.at(pe + 24, size); wide = o[:2] == b"\x0b\x02"; first = 112 if wide else 96
        s.dirs = [struct.unpack_from("<2I", o, i) for i in range(first, min(len(o) - 7, first + 128), 8)]
        t = s.at(pe + 24 + size, min(n, 96) * 40); s.parts = [struct.unpack_from("<4I", t, i + 8) for i in range(0, len(t) - 39, 40)]
    def at(s, o, n): s.f.seek(o); return s.f.read(n)
    def spot(s, rva):
        for size, at, raw, off in s.parts:
            if at <= rva < at + max(size, raw): return off + rva - at
        raise ValueError
    def imports(s):
        out = []
        with contextlib.suppress(ValueError, IndexError, struct.error):
            o = s.spot(s.dirs[1][0])
            for i in range(400):
                r = struct.unpack("<5I", s.at(o + i * 20, 20))
                if not r[3]: break
                out.append(s.at(s.spot(r[3]), 80).split(b"\0")[0].decode("latin-1").lower())
        return out
    def things(s, kind):
        """resources of a kind: {id: bytes}"""
        base = s.spot(s.dirs[2][0]); out = {}
        def rows(o):
            h = s.at(base + o, 16); n = sum(struct.unpack_from("<2H", h, 12)); t = s.at(base + o + 16, min(n, 4096) * 8)
            return [struct.unpack_from("<2I", t, i) for i in range(0, len(t) - 7, 8)]
        for k, o in rows(0):
            if k != kind or not o >> 31: continue
            for name, p in rows(o & 0x7fffffff):
                for _, q in rows(p & 0x7fffffff)[:1] if p >> 31 else []:
                    rva, size = struct.unpack("<2I", s.at(base + q, 8)); out[name] = s.at(s.spot(rva), min(size, 4 << 20))
        return out
    def words(s):
        """what the maker wrote down: name, maker, version"""
        out = {}
        with contextlib.suppress(ValueError, IndexError, struct.error, StopIteration):
            t = next(iter(s.things(16).values())).decode("utf-16-le", "replace")
            for k in ("ProductName", "FileDescription", "CompanyName", "ProductVersion", "OriginalFilename"):
                if m := re.search(k + r"\0+([^\0]{1,120})", t): out[k] = m[1].strip()
        return out
    def icon(s):
        with contextlib.suppress(ValueError, IndexError, struct.error, StopIteration):
            g = next(iter(s.things(14).values())); best = max((struct.unpack_from("<4B2HIH", g, 6 + 14 * i) for i in range(struct.unpack_from("<H", g, 4)[0])), key=lambda r: ((r[0] or 256), r[5]))
            b = s.things(3)[best[7]]; return b if b[:4] == b"\x89PNG" else bitmap(b)
        return b""


SETUP = re.compile(r"(?i)set-?up|install|patch(er)?\b|redist")
def windows(p):
    """{name, maker, version, chip, setup, game, icon: bytes}"""
    if p.suffix.lower() == ".msi":
        with open(p, "rb") as f:
            if f.read(8) != b"\xd0\xcf\x11\xe0\xa1\xb1\x1a\xe1": raise ValueError("not an installer")
        return dict(name=tidy(p.stem), maker="", version="", chip="x64", setup=True, game=False, icon=b"")
    with open(p, "rb") as f:
        e = Exe(f); w = e.words(); lib = set(e.imports()); f.seek(0); head = f.read(3 << 20)
        near = {x.name.lower() for x in p.parent.iterdir()} if len(p.parts) > 2 else set()
        made = any(x in head for x in (b"Inno Setup", b"Nullsoft", b"InstallShield", b"WiX Toolset", b"wixburn", b"I\0n\0s\0t\0a\0l\0l\0e\0r"))
        name = w.get("ProductName") or w.get("FileDescription") or ""
        return dict(name=name if len(re.sub(r"\W", "", name)) > 1 else tidy(p.stem), maker=w.get("CompanyName", ""), version=w.get("ProductVersion", ""), chip=e.chip, icon=e.icon(),
            setup=bool(SETUP.search(p.stem) or SETUP.search(w.get("FileDescription", "")) or made and not (near & {"unins000.exe", "uninstall.exe"})),
            game=bool(near & {"unityplayer.dll", "steam_api.dll", "steam_api64.dll", "eossdk-win64-shipping.dll"} or any(re.match(r"xinput|d3d12|vulkan-1", x) for x in lib) or p.stem.lower().endswith("-shipping")))
def tidy(s): return re.sub(r"[_\s]+", " ", re.sub(r"(?i)[-_. ]*(setup|install(er)?|x64|x86|win(32|64)|amd64|\(\d+\))(?=$|[-_. ])", " ", s)).strip(" -_.") or s


# ---- Android
def strings(b, o):
    _, head, size, n, _, flags, start = struct.unpack_from("<2H5I", b, o); out = []
    for i in range(min(n, 400_000)):
        p = o + start + struct.unpack_from("<I", b, o + head + 4 * i)[0]
        if flags & 256:
            p += 2 if b[p] & 128 else 1; k = b[p]; p += 1
            if k & 128: k = (k & 127) << 8 | b[p]; p += 1
            out.append(b[p:p + k].decode("utf-8", "replace"))
        else:
            k = struct.unpack_from("<H", b, p)[0]; p += 2
            if k & 32768: k = (k & 32767) << 16 | struct.unpack_from("<H", b, p)[0]; p += 2
            out.append(b[p:p + k * 2].decode("utf-16-le", "replace"))
    return out
IDS = {0x01010001: "label", 0x01010002: "icon", 0x0101020c: "minSdkVersion", 0x0101021c: "versionName"}
def manifest(b):
    """[(tag, {attribute: text or number or ("ref", id)})]"""
    out, o, words, ids = [], 8, [], []
    while o + 8 <= len(b):
        kind, _, size = struct.unpack_from("<2HI", b, o)
        if size < 8: break
        if kind == 1: words = strings(b, o)
        elif kind == 0x180: ids = struct.unpack_from(f"<{(size - 8) // 4}I", b, o + 8)
        elif kind == 0x102:
            tag, first, each, n = struct.unpack_from("<I3H", b, o + 20); a = {}
            for i in range(n):
                _, k, raw, _, _, t, v = struct.unpack_from("<3IH2BI", b, o + 16 + first + i * each)
                name = IDS.get(ids[k], words[k]) if k < len(ids) else words[k]
                a[name] = words[v] if t == 3 else ("ref", v) if t == 1 else v
            out.append((words[tag], a))
        o += size
    return out
def resource(b, want, depth=0):
    """every value a resource has: [(density, language, text)]"""
    out, o, pool = [], struct.unpack_from("<H", b, 2)[0], []
    while o + 8 <= len(b):
        kind, head, size = struct.unpack_from("<2HI", b, o)
        if size < 8: break
        if kind == 1: pool = strings(b, o)
        elif kind == 0x200 and struct.unpack_from("<I", b, o + 8)[0] == want >> 24:
            p, end = o + head, o + size
            while p + 8 <= end:
                k, h, s = struct.unpack_from("<2HI", b, p)
                if s < 8: break
                if k == 0x201 and b[p + 8] == want >> 16 & 255:
                    flags, n, start = b[p + 9], *struct.unpack_from("<2I", b, p + 12); i = want & 65535; e = None
                    if flags & 1: e = next((x[1] * 4 for x in (struct.unpack_from("<2H", b, p + h + 4 * j) for j in range(n)) if x[0] == i), None)
                    elif i < n:
                        e = struct.unpack_from("<H", b, p + h + 2 * i)[0] if flags & 2 else struct.unpack_from("<I", b, p + h + 4 * i)[0]
                        e = None if e == (65535 if flags & 2 else 0xffffffff) else e * 4 if flags & 2 else e
                    if e is not None:
                        q = p + start + e; es, ef = struct.unpack_from("<2H", b, q); lang = b[p + 28:p + 30].strip(b"\0").decode("latin-1"); dens = struct.unpack_from("<H", b, p + 34)[0]
                        if ef & 8: t, v = ef >> 8, struct.unpack_from("<I", b, q + 4)[0]
                        elif not ef & 1: t, v = b[q + es + 3], struct.unpack_from("<I", b, q + es + 4)[0]
                        else: t = v = 0
                        if t == 3 and v < len(pool): out.append((dens, lang, pool[v]))
                        elif t == 1 and depth < 5: out += resource(b, v, depth + 1)
                p += s
        o += size
    return out
def android(p):
    """{name, package, version, least, chips, icon: bytes}"""
    with zipfile.ZipFile(p) as z:
        names = z.namelist(); get = lambda n: z.read(n) if n in names and z.getinfo(n).file_size < 200 << 20 else b""
        m = manifest(get("AndroidManifest.xml")); top = next((a for t, a in m if t == "manifest"), {}); app = next((a for t, a in m if t == "application"), {}); sdk = next((a for t, a in m if t == "uses-sdk"), {})
        if not isinstance(top.get("package"), str) or not re.fullmatch(r"[A-Za-z][\w]*(\.[A-Za-z][\w]*)+", top["package"]): raise ValueError("not an app")
        table = get("resources.arsc"); label, icon = app.get("label"), b""
        with contextlib.suppress(ValueError, IndexError, struct.error):
            if isinstance(label, tuple): label = next((x[2] for x in sorted(resource(table, label[1]), key=lambda x: (x[1] != "", x[1] != "en"))), "")
        with contextlib.suppress(ValueError, IndexError, struct.error):
            if isinstance(app.get("icon"), tuple):
                for x in sorted(resource(table, app["icon"][1]), key=lambda x: -x[0] if x[0] < 65534 else 0):
                    if x[2].endswith((".png", ".webp")) and (icon := get(x[2])): break
        low = sdk.get("minSdkVersion", 1); v = top.get("versionName", "")
        return dict(name=label if isinstance(label, str) and label else tidy(p.stem), package=top["package"], version=v if isinstance(v, str) else "", least=low if isinstance(low, int) else 1, chips=sorted({n.split("/")[1] for n in names if re.match(r"lib/[^/]+/[^/]+\.so$", n)}), icon=icon)


# ---- macOS
def seven(*a, **k): return subprocess.run(["7z", *a], capture_output=True, stdin=subprocess.DEVNULL, timeout=600, **k)
def inside(p, room):
    """the file that holds the folders, and what is in it. Some images wrap a whole disk, with the volume as one large file"""
    for _ in range(3):
        r = seven("l", "-slt", "-ba", "-p-", str(p)); names = [x[7:] for x in r.stdout.decode("utf-8", "replace").splitlines() if x.startswith("Path = ")]
        if not names: raise ValueError("locked" if b"password" in (r.stdout + r.stderr).lower() or b"encrypted" in (r.stdout + r.stderr).lower() else "not a disk image")
        disk = next((n for n in names if re.search(r"(?i)\.(hfsx?|apfs)$", n)), "")
        if not disk or any(".app/" in n for n in names): break
        seven("e", "-y", "-p-", f"-o{room}", str(p), disk); p = Path(room) / Path(disk).name
    return p, names
def chips(b):
    kinds = {7: "x86", 0x1000007: "x64", 0x100000c: "arm64", 18: "ppc", 0x1000012: "ppc64"}
    if b[:4] == b"\xca\xfe\xba\xbe": return [kinds.get(struct.unpack_from(">I", b, 8 + 20 * i)[0], "other") for i in range(min(8, struct.unpack_from(">I", b, 4)[0])) if len(b) > 28 + 20 * i]
    if b[:4] in (b"\xcf\xfa\xed\xfe", b"\xce\xfa\xed\xfe"): return [kinds.get(struct.unpack_from("<I", b, 4)[0], "other")]
    return ["ppc"] if b[:4] == b"\xfe\xed\xfa\xce" else []
def icns(b):
    best, o = (0, b""), 8
    while b[:4] == b"icns" and o + 8 <= len(b):
        n = struct.unpack_from(">I", b, o + 4)[0]; d = b[o + 8:o + n]
        if n < 8: break
        if d[:4] == b"\x89PNG" and len(d) > 24: best = max(best, (-abs(struct.unpack_from(">I", d, 16)[0] - 256), d)) if best[1] else (-abs(struct.unpack_from(">I", d, 16)[0] - 256), d)
        o += n
    return best[1]
def mac(p):
    """{name, version, chips, app: path inside, run: its program, pkg: an installer inside, icon: bytes}"""
    none = dict(name=tidy(p.stem), version="", maker="", chips=[], app="", run="", pkg="", icon=b"")
    if p.suffix.lower() == ".pkg":
        with open(p, "rb") as f:
            if f.read(4) != b"xar!": raise ValueError("not an installer")
        return none | {"pkg": p.name}
    with tempfile.TemporaryDirectory(prefix="ararya-") as room:
        at, names = inside(p, room); plain = [n for n in names if "/." not in "/" + n]
        lists = sorted((n for n in plain if re.search(r"\.app/Contents/Info\.plist$", n) and n.count(".app/") == 1), key=lambda n: (n.count("/"), bool(re.search(r"(?i)unins", n)), n))
        if not lists: return none | {"pkg": min((n for n in plain if n.lower().endswith((".pkg", ".mpkg"))), key=lambda n: n.count("/"), default="")}
        app = lists[0][:-len("/Contents/Info.plist")]
        def get(n):
            with subprocess.Popen(["7z", "e", "-so", "-p-", str(at), n], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, stdin=subprocess.DEVNULL) as q: b = q.stdout.read(16 << 20); q.kill()
            return b
        try: d = plistlib.loads(get(lists[0]))
        except Exception: d = {}
        text = lambda k: d[k] if isinstance(d.get(k), str) else ""
        run = text("CFBundleExecutable") or Path(app).stem; run = run if "/" not in run and run not in (".", "..") else Path(app).stem; pic = text("CFBundleIconFile"); pic = pic if pic.endswith(".icns") else pic + ".icns"
        return none | dict(name=text("CFBundleDisplayName") or text("CFBundleName") or Path(app).stem, version=text("CFBundleShortVersionString"), app=app, run=run, chips=chips(get(f"{app}/Contents/MacOS/{run}")[:4096]), icon=icns(get(f"{app}/Contents/Resources/{pic}")) if "/" not in pic else b"")
def unpack(p, app, to):
    """puts the app of an image in a folder. Links that lead out of it are left out"""
    with tempfile.TemporaryDirectory(prefix="ararya-") as room:
        at, _ = inside(p, room); seven("x", "-y", "-p-", f"-o{to}", str(at), app)
    top = (Path(to) / app).resolve()
    if not top.is_dir() or Path(to).resolve() not in top.parents: raise ValueError("nothing came out")
    for f in top.rglob("*"):
        if f.is_symlink() and top not in f.resolve().parents: f.unlink()
    for f in (top / "Contents/MacOS").glob("*"):
        if f.is_file() and not f.is_symlink(): f.chmod(0o755)
    return top
