#!/usr/bin/env python3
"""A look inside a file without opening it, for modules/look (space in the file manager).
  look.py PATH             what it is and what to show of it (JSON)
  look.py page PATH N      a page of a PDF as a picture
Files are only read."""
import hashlib, json, mimetypes, os, re, shutil, subprocess, sys, time, zipfile
from pathlib import Path
from urllib.parse import unquote, urlparse

CACHE = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}") / "ararya-look"
PLAIN = {".png", ".jpg", ".jpeg", ".gif", ".bmp", ".svg", ".ico", ".ppm"}             # Qt shows these by itself
MORE = {".webp", ".avif", ".heic", ".heif", ".jxl", ".tif", ".tiff", ".tga", ".exr", ".psd", ".qoi", ".dds", ".xcf"}
VIDEO = {".mp4", ".mkv", ".webm", ".mov", ".avi", ".m4v", ".mpg", ".mpeg", ".ts", ".m2ts", ".wmv", ".flv", ".3gp", ".ogv"}
SOUND = {".mp3", ".flac", ".ogg", ".opus", ".m4a", ".wav", ".aac", ".wma", ".aiff", ".aif", ".mka", ".oga"}
PACKED = re.compile(r"\.(zip|7z|rar|tar|tgz|tbz2?|txz|tzst|tar\.\w+|jar|apk|xapk|iso|cbz|cbr|deb|rpm|cab|whl|pkg\.tar\.\w+)$", re.I)
FONT = {".ttf", ".otf", ".ttc", ".woff", ".woff2"}
WORDS = {".docx": "word/document.xml", ".odt": "content.xml", ".ods": "content.xml", ".odp": "content.xml"}


def run(*a, t=8):
    try: r = subprocess.run(a, capture_output=True, stdin=subprocess.DEVNULL, timeout=t); return r.returncode, r.stdout
    except (OSError, subprocess.TimeoutExpired): return 127, b""


def shut(p, *a, t=8):
    """Reads one file with a program that can touch nothing else: no internet, not your other files. Previews open what you just downloaded, so a trap in it stays in there"""
    if not FENCE: return run(*(str(p) if w == ORIGINAL else w for w in a), t=t)
    CACHE.mkdir(mode=0o700, exist_ok=True); p = os.path.realpath(p); have = [x for x in ("/lib", "/lib64", "/bin", "/sbin", "/etc/fonts", "/etc/ld.so.cache", "/etc/alternatives") if os.path.exists(x)]
    return run("bwrap", "--unshare-all", "--die-with-parent", "--new-session", "--clearenv", "--setenv", "PATH", "/usr/bin", "--setenv", "LANG", "C.UTF-8", "--ro-bind", "/usr", "/usr", *(w for x in have for w in ("--ro-bind", x, x)), "--proc", "/proc", "--dev", "/dev", "--tmpfs", "/tmp", "--bind", str(CACHE), str(CACHE), "--ro-bind", p, p, *(p if w == ORIGINAL else w for w in a), t=t)


ORIGINAL = "\0"          # stands for the file itself in shut()
try: FENCE = subprocess.run(["bwrap", "--unshare-all", "--ro-bind", "/", "/", "/usr/bin/true"], capture_output=True, timeout=4).returncode == 0
except (OSError, subprocess.TimeoutExpired): FENCE = False


def natural(s): return [(0, int(x), "") if x.isdigit() else (1, 0, x) for x in re.split(r"(\d+)", s.lower()) if x]


def spot(p, end):
    """a picture made for this one look; those of before leave after an hour"""
    CACHE.mkdir(mode=0o700, exist_ok=True); st = p.stat()
    for f in CACHE.iterdir():
        if time.time() - f.stat().st_mtime > 3600: f.unlink(missing_ok=True)
    return CACHE / (hashlib.sha1(f"{p}:{st.st_mtime_ns}:{st.st_size}:{end}".encode()).hexdigest() + end)


def page(p, n):
    to = spot(p, f"-{n}.png")
    if not to.exists(): shut(p, "pdftoppm", "-f", str(n), "-l", str(n), "-singlefile", "-scale-to", "1500", "-png", ORIGINAL, str(to)[:-4], t=20)
    return str(to) if to.exists() else ""


def listing(p):
    try: names = sorted((x for x in os.scandir(p) if not x.name.startswith(".")), key=lambda x: (not x.is_dir(), natural(x.name)))
    except OSError as e: return {"kind": "none", "why": e.strerror}
    return {"kind": "list", "total": len(names), "items": [{"name": x.name, "dir": x.is_dir()} for x in names[:400]]}


def archive(p):
    code, out = shut(p, "bsdtar", "-tf", ORIGINAL, t=6); names = [l for l in out.decode(errors="replace").splitlines() if l]
    if not names and shutil.which("7z"):
        code, out = shut(p, "7z", "l", "-ba", "-slt", "-p", ORIGINAL, t=6); names = re.findall(r"^Path = (.+)$", out.decode(errors="replace"), re.M)
    if not names: return {"kind": "none", "why": "It is packed, and its list can not be read"}
    return {"kind": "list", "total": len(names), "items": [{"name": n.rstrip("/"), "dir": n.endswith("/")} for n in names[:400]]}


def media(p, kind):
    code, out = shut(p, "ffprobe", "-v", "error", "-show_entries", "format=duration:format_tags=title,artist,album:stream=codec_type,width,height", "-of", "json", ORIGINAL); d = {}
    try: d = json.loads(out)
    except ValueError: pass
    f = d.get("format", {}); tags = {k.lower(): v for k, v in f.get("tags", {}).items()}; v = next((s for s in d.get("streams", []) if s.get("codec_type") == "video"), {})
    got = {"kind": kind, "seconds": float(f.get("duration") or 0), "title": tags.get("title", ""), "by": " · ".join(x for x in (tags.get("artist"), tags.get("album")) if x)}
    if kind == "video" and v: got["shape"] = f"{v.get('width')} × {v.get('height')}"; got["ratio"] = v.get("width", 16) / max(1, v.get("height", 9))
    if kind == "audio" and v:
        to = spot(p, "-cover.png"); to.exists() or shut(p, "ffmpeg", "-v", "error", "-y", "-i", ORIGINAL, "-an", "-frames:v", "1", "-vf", "scale=600:-2", str(to)); got["cover"] = str(to) if to.exists() else ""
    return got


def text(p):
    with open(p, "rb") as f: raw = f.read(200_001)
    if b"\0" in raw[:8000] and not raw.startswith((b"\xff\xfe", b"\xfe\xff")): return None
    cut = len(raw) > 200_000; raw = raw[:200_000]
    if raw.startswith((b"\xff\xfe", b"\xfe\xff")): t = raw.decode("utf-16", "replace")
    else:
        try: t = raw.decode()
        except UnicodeDecodeError as e:
            if e.start < len(raw) - 4 and sum(b < 9 or 13 < b < 32 for b in raw[:8000]) > 20: return None
            t = raw.decode(errors="replace") if e.start >= len(raw) - 4 else raw.decode("latin-1")
    lines = t.splitlines(); return {"kind": "text", "text": "\n".join(l[:1000] for l in lines[:3000]), "lines": len(lines), "cut": cut or len(lines) > 3000}


def document(p, part):
    with zipfile.ZipFile(p) as z:
        if z.getinfo(part).file_size > 30_000_000: return None
        x = z.read(part).decode(errors="replace")
    x = re.sub(r"</(w:p|text:p|text:h|table:table-row)>", "\n", x); x = re.sub(r"<(w:tab|text:tab|text:s)\b[^>]*>|</table:table-cell>", "\t", x); x = re.sub(r"<[^>]+>", "", x)
    for a, b in (("&lt;", "<"), ("&gt;", ">"), ("&quot;", '"'), ("&apos;", "'"), ("&amp;", "&")): x = x.replace(a, b)
    return {"kind": "text", "text": re.sub(r"\n{3,}", "\n\n", x).strip()[:200_000], "prose": True} if x.strip() else None


def inside(p):
    end = p.suffix.lower()
    if p.is_dir(): return listing(p)
    if not p.is_file(): return {"kind": "none", "why": "This is not a file that can be shown"}
    if p.stat().st_size == 0: return {"kind": "none", "why": "It is empty"}
    if end in PLAIN: return {"kind": "image", "file": str(p), "moves": end == ".gif"}
    if end in MORE:
        to = spot(p, ".png"); to.exists() or shut(p, "ffmpeg", "-v", "error", "-y", "-i", ORIGINAL, "-frames:v", "1", "-vf", "scale='min(2400,iw)':-2", str(to), t=20)
        if to.exists(): return {"kind": "image", "file": str(to)}
    if end in VIDEO: return media(p, "video")
    if end in SOUND: return media(p, "audio")
    if end == ".pdf":
        n = re.search(rb"^Pages:\s+(\d+)", shut(p, "pdfinfo", ORIGINAL)[1], re.M); first = page(p, 1)
        return {"kind": "pdf", "pages": int(n[1]) if n else 1, "file": first} if first else {"kind": "none", "why": "It needs a password" if n is None else "Its pages can not be shown"}
    if end in FONT: return {"kind": "font", "file": str(p)}
    if end in WORDS:
        try:
            if got := document(p, WORDS[end]): return got
        except (OSError, KeyError, zipfile.BadZipFile): pass
    if PACKED.search(p.name): return archive(p)
    return text(p) or {"kind": "none", "why": ""}


def look(path):
    if path.startswith("file:"): path = unquote(urlparse(path).path)
    p = Path(os.path.abspath(os.path.expanduser(path)))
    if not os.path.lexists(p): return {"path": str(p), "name": p.name, "kind": "none", "why": "It is not there any more", "near": []}
    st = p.lstat() if p.is_symlink() and not p.exists() else p.stat()
    try: near = [str(p.parent / n) for n in sorted((n for n in os.listdir(p.parent) if not n.startswith(".") or n == p.name), key=natural)]
    except OSError: near = [str(p)]
    i = near.index(str(p)) if str(p) in near else 0
    d = {"path": str(p), "name": p.name or "/", "size": st.st_size if p.is_file() else -1, "time": st.st_mtime * 1000, "type": "Folder" if p.is_dir() else mimetypes.guess_type(p.name)[0] or "",
        "before": near[i - 1] if i > 0 else "", "after": near[i + 1] if i + 1 < len(near) else "", "at": i + 1, "of": len(near)}
    try: return d | inside(p)
    except (OSError, ValueError) as e: return d | {"kind": "none", "why": getattr(e, "strerror", "") or "It can not be read"}


if __name__ == "__main__":
    a = sys.argv[1:]
    if len(a) == 3 and a[0] == "page": print(json.dumps({"n": int(a[2]), "file": page(Path(a[1]), int(a[2]))}))
    elif a: print(json.dumps(look(a[0])))
    else: sys.exit(__doc__)
