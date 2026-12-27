"""Where files are usually kept, and which were used last. For the windows that choose files."""
import os, re, xml.etree.ElementTree as ET
from pathlib import Path
from urllib.parse import unquote, urlparse
from gi.repository import GLib

HOME = Path.home()


def places():
    out, seen = [], set()
    def add(name, icon, path, group=0):
        path = str(path)
        if path and path not in seen and os.path.isdir(path): seen.add(path); out.append({"name": name, "icon": icon, "path": path, "group": group})
    add("Home", "home", HOME)
    U = GLib.UserDirectory
    for name, icon, d in (("Desktop", "desktop_windows", U.DIRECTORY_DESKTOP), ("Downloads", "download", U.DIRECTORY_DOWNLOAD), ("Documents", "description", U.DIRECTORY_DOCUMENTS), ("Pictures", "image", U.DIRECTORY_PICTURES), ("Videos", "movie", U.DIRECTORY_VIDEOS), ("Music", "music_note", U.DIRECTORY_MUSIC)): add(name, icon, GLib.get_user_special_dir(d) or "")
    try:
        for l in (HOME / ".config/gtk-3.0/bookmarks").read_text().splitlines():
            uri, _, name = l.partition(" "); p = unquote(urlparse(uri).path)
            if uri.startswith("file://"): add(name or os.path.basename(p), "bookmark", p, 1)
    except OSError: pass
    try:
        for l in Path("/proc/self/mounts").read_text().splitlines():
            p = re.sub(r"\\(\d{3})", lambda m: chr(int(m[1], 8)), l.split()[1])
            if p.startswith(("/run/media/", "/media/", "/mnt/")): add(os.path.basename(p), "hard_drive", p, 2)
    except OSError: pass
    add("This computer", "computer", "/", 2)
    return out


def recent():
    try: marks = ET.parse(HOME / ".local/share/recently-used.xbel").getroot().findall("bookmark")
    except (OSError, ET.ParseError): return []
    out = []
    for m in sorted(marks, key=lambda m: m.get("modified", ""), reverse=True):
        p = unquote(urlparse(m.get("href", "")).path)
        try: s = os.stat(p)
        except (OSError, ValueError): continue
        if os.path.isfile(p): out.append([os.path.basename(p), "f", s.st_size, int(s.st_mtime), False, p])
        if len(out) == 80: break
    return out
