"""Shortcuts that an installer left behind, and the programs they point to."""
import contextlib, re, struct
from pathlib import Path
from . import wine

def drive(layer): r = wine.room(layer); return r / "drive_c" if (r / "drive_c").is_dir() else r / "pfx/drive_c"

def unix(layer, w):
    """C:\\Program Files\\x.exe as a path here; Windows does not mind capitals"""
    w = w.strip().strip('"').replace("\\", "/")
    if re.match(r"(?i)z:/", w): return Path(w[2:])
    if not re.match(r"(?i)c:/", w): return None
    at = drive(layer)
    for part in [x for x in w[3:].split("/") if x]:
        if part == "..": return None
        if not (at / part).exists():
            with contextlib.suppress(OSError): part = next((x.name for x in at.iterdir() if x.name.lower() == part.lower()), part)
        at = at / part
    return at

def shortcut(b):
    """target, arguments and folder of a .lnk"""
    if b[:4] != b"L\0\0\0": raise ValueError
    flags, o, target = struct.unpack_from("<I", b, 20)[0], 76, ""
    if flags & 1: o += 2 + struct.unpack_from("<H", b, o)[0]
    if flags & 2:
        size, head, have, _, base = struct.unpack_from("<5I", b, o)
        if have & 1:
            if head >= 36 and (u := struct.unpack_from("<I", b, o + 28)[0]): target = b[o + u:].decode("utf-16-le", "replace").split("\0")[0]
            else: target = b[o + base:].split(b"\0")[0].decode("cp1252", "replace")
        o += size
    said = {}
    for bit, name in ((4, "name"), (8, "near"), (16, "folder"), (32, "args"), (64, "icon")):
        if flags & bit:
            n = struct.unpack_from("<H", b, o)[0]; o += 2; wide = 2 if flags & 128 else 1; said[name] = b[o:o + n * wide].decode("utf-16-le" if wide == 2 else "cp1252", "replace"); o += n * wide
    clean = lambda t: t.split("\0")[0]; return clean(target), clean(said.get("args", "")), clean(said.get("folder", ""))

DULL = re.compile(r"(?i)unins|remove|read ?me|help|manual|web ?site|home ?page|licen[cs]e|documentation|release notes|what'?s new|report|update|crash|repair|redist|setup|install")

def links(layer):
    at = drive(layer); out = {}
    for d in [at / "ProgramData/Microsoft/Windows/Start Menu", at / "users/Public/Desktop", *at.glob("users/*/AppData/Roaming/Microsoft/Windows/Start Menu"), *at.glob("users/*/Desktop")]:
        for f in d.rglob("*") if d.is_dir() else []:
            with contextlib.suppress(OSError):
                if f.suffix.lower() == ".lnk" and f.is_file(): out[f] = f.stat().st_mtime_ns
    return out

def programs(layer):
    out = {}
    for n in ("Program Files", "Program Files (x86)"):
        for f in (drive(layer) / n).glob("*/**/*.[eE][xX][eE]"): out[f] = 1
    for f in drive(layer).glob("users/*/AppData/Local/**/*.[eE][xX][eE]"):
        if "Temp" not in f.parts: out[f] = 1
    return out
