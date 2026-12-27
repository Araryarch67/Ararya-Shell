"""The file somebody clicked: what it is, and its picture."""
import contextlib, os, struct, subprocess, time, zipfile
from pathlib import Path
import peek
from . import shelf, ways
from .base import Bad, KINDS, PICS

def picture(k, b):
    ext = ".png" if b[:4] == b"\x89PNG" else ".webp" if b[:4] == b"RIFF" else ""
    if not ext: return ""
    f = PICS / (k + ext); f.parent.mkdir(parents=True, exist_ok=True); f.write_bytes(b); mine = {g.get("icon") for g in shelf.book().values()}
    for x in PICS.iterdir():                 # of files that were only looked at
        if str(x) not in mine and time.time() - x.stat().st_mtime > 86400: x.unlink(missing_ok=True)
    return str(f)

def look(p):
    k = shelf.key(p); kind = KINDS[p.suffix.lower()]; out = dict(id=k, file=str(p), kind=kind, size=p.stat().st_size, known=bool(shelf.known(p)), site="", trouble="")
    with contextlib.suppress(OSError, ValueError):
        import urllib.parse; out["site"] = urllib.parse.urlsplit(os.getxattr(p, "user.xdg.origin.url").decode()).hostname or ""
    try: d = {"windows": peek.windows, "android": peek.android, "mac": peek.mac}[kind](p)
    except (ValueError, IndexError, KeyError, struct.error, UnicodeError, zipfile.BadZipFile, NotImplementedError, RuntimeError, subprocess.SubprocessError) as e: raise Bad("This disk image is locked with a password. Runner can not open those" if str(e) == "locked" else "This file is broken, or it is not what its name says. Try to download it again")
    d["icon"] = picture(k, d["icon"]); d["name"] = " ".join(d["name"].split())[:80]
    if kind == "windows":
        w = ways.turned(); d["layer"] = "proton" if "proton" in w and (d["game"] or "wine" not in w) or d["game"] and not w else "wine"
        if d["chip"] in ("arm", "arm64", "other"): out["trouble"] = "This program is made for computers with an ARM processor. Look for the x64 or 64-bit download"
        if d["chip"] == "dos": out["trouble"] = "This is a program for MS-DOS. DOSBox runs those"
    elif kind == "mac":
        d["layer"] = "mac"; out["setup"] = True
        if not d["app"] and not d["pkg"]: out["trouble"] = "There is no app in this disk image, only files. Open it with Ark to get them"
        elif d["chips"] and not {"x64", "x86"} & set(d["chips"]): out["trouble"] = "This app is made for " + ("Macs with an Apple chip. Look for the Intel or Universal download" if "arm64" in d["chips"] else "very old Macs with a PowerPC processor")
    else: d |= {"api": "30" if d["chips"] and not {"x86_64", "x86", "arm64-v8a"} & set(d["chips"]) else "34"}
    return out | d

def preview(p, to):
    d = peek.windows(p) if KINDS[p.suffix.lower()] == "windows" else peek.android(p) if KINDS[p.suffix.lower()] == "android" else peek.mac(p)
    if d["icon"][:4] != b"\x89PNG": raise Bad("It has no picture")
    Path(to).write_bytes(d["icon"]); return {"done": True}
