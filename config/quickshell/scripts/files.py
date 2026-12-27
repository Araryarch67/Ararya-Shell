#!/usr/bin/env python3
"""What is in a folder (JSON).  files.py list PATH | mkdir PATH | places"""
import hashlib, json, os, sys
from urllib.parse import quote

CACHE = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "thumbnails")


def thumb(path):
    """The small picture other apps already made of a video or a document."""
    if not path.lower().endswith((".mp4", ".mkv", ".webm", ".mov", ".avi", ".m4v", ".pdf")): return ""
    name = hashlib.md5(("file://" + quote(os.fsencode(path), safe="/!$&'()*+,;=:@~")).encode()).hexdigest() + ".png"
    return next((p for s in ("large", "x-large", "normal") if os.path.exists(p := os.path.join(CACHE, s, name))), "")


if sys.argv[1] == "places":
    sys.dont_write_bytecode = True; sys.path.insert(0, os.path.dirname(os.path.realpath(__file__)))
    from parts.places import places, recent
    sys.stdout.write(json.dumps({"places": places(), "recent": recent()})); sys.exit()
what, path = sys.argv[1], os.path.abspath(os.path.expanduser(sys.argv[2]))
out = {"path": path, "items": [], "error": ""}
try:
    if what == "mkdir": os.mkdir(path)
    if not os.path.isdir(path): path = out["path"] = os.path.dirname(path)
    with os.scandir(path) as d:
        for e in d:
            try: s = e.stat()
            except OSError:
                try: s = e.stat(follow_symlinks=False)
                except OSError: continue
            out["items"].append([e.name, "d" if e.is_dir() else "f", s.st_size, int(s.st_mtime), e.name.startswith("."), (p := os.path.join(path, e.name)), thumb(p)])
    out["write"] = os.access(path, os.W_OK)
except OSError as e: out["error"] = {13: "You may not look in here", 17: "That name is taken"}.get(e.errno, e.strerror)
sys.stdout.buffer.write(json.dumps(out, ensure_ascii=False).encode(errors="replace"))
