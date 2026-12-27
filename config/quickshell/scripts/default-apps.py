#!/usr/bin/env python3
"""Default apps for Ararya Shell Settings.
  default-apps.py list           what can open each kind of file, and what does now (JSON)
  default-apps.py set ROLE ID    make an app the default for a role
Files go to ~/.config/mimeapps.list; SUPER+Enter, SUPER+E and SUPER+B read ~/.config/hypr/apps-data.lua."""
import configparser, json, os, re, shlex, subprocess, sys
from pathlib import Path

HOME = Path.home()
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
DATA = [Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share")] + [Path(d) for d in (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":") if d]
LIST = CONFIG / "mimeapps.list"
VIDEO = "mp4 x-matroska webm x-msvideo quicktime mpeg x-flv ogg 3gpp 3gpp2 mp2t x-ms-wmv x-m4v x-ogm+ogg vnd.avi x-theora+ogg vnd.mpegurl".split()
IMAGE = "png jpeg webp gif avif heif heic jxl bmp tiff svg+xml svg+xml-compressed x-icon vnd.microsoft.icon qoi x-tga x-portable-pixmap x-portable-graymap x-portable-bitmap x-portable-anymap x-exr x-dds".split()
AUDIO = "mpeg flac ogg x-vorbis+ogg x-opus+ogg opus mp4 x-m4a aac x-wav wav vnd.wave webm x-flac+ogg x-ms-wma aiff x-aiff x-matroska".split()
# role: name, icon, the type an app must open to be offered, every type that is set
ROLES = {
    "browser": ("Web browser", "public", "x-scheme-handler/https", ["x-scheme-handler/http", "x-scheme-handler/https", "text/html", "application/xhtml+xml", "x-scheme-handler/about", "x-scheme-handler/unknown"]),
    "terminal": ("Terminal", "terminal", None, []),
    "files": ("File manager", "folder", "inode/directory", ["inode/directory"]),
    "editor": ("Text editor", "edit_note", "text/plain", ["text/plain", "text/markdown", "text/x-log", "text/x-readme", "text/css", "text/x-csrc", "text/x-python", "text/x-python3", "text/javascript", "application/javascript", "application/json", "application/x-shellscript", "application/toml", "application/yaml", "application/xml"]),
    "image": ("Images", "image", "image/png", ["image/" + t for t in IMAGE]),
    "video": ("Videos", "movie", "video/mp4", ["video/" + t for t in VIDEO]),
    "music": ("Music", "music_note", "audio/mpeg", ["audio/" + t for t in AUDIO]),
    "pdf": ("PDF", "picture_as_pdf", "application/pdf", ["application/pdf"]),
    "archive": ("Archives", "folder_zip", "application/zip", ["application/zip", "application/x-7z-compressed", "application/vnd.rar", "application/x-rar", "application/x-tar", "application/x-compressed-tar", "application/x-xz-compressed-tar", "application/x-zstd-compressed-tar", "application/x-bzip2-compressed-tar", "application/gzip", "application/x-xz", "application/zstd"]),
    "mail": ("Email", "mail", "x-scheme-handler/mailto", ["x-scheme-handler/mailto"]),
}


def ini(path):
    p = configparser.RawConfigParser(strict=False, delimiters=("=",), comment_prefixes=("#",))
    p.optionxform = str
    try: p.read(path, encoding="utf-8")
    except (configparser.Error, UnicodeDecodeError): pass
    return p


def apps():
    out = {}
    for base in DATA:
        root = base / "applications"
        for f in sorted(root.rglob("*.desktop")) if root.is_dir() else []:
            name = str(f.relative_to(root)).replace("/", "-")
            if name in out: continue
            p = ini(f)
            if not p.has_section("Desktop Entry"): continue
            e = p["Desktop Entry"]
            out[name] = {"id": name, "name": e.get("Name", name), "icon": e.get("Icon", ""), "exec": e.get("Exec", ""), "types": set(filter(None, e.get("MimeType", "").split(";"))),
                "cats": set(e.get("Categories", "").split(";")), "hidden": e.get("Hidden", "").lower() == "true", "nodisplay": e.get("NoDisplay", "").lower() == "true", "tui": e.get("Terminal", "").lower() == "true"}
    return {k: v for k, v in out.items() if not v["hidden"] and v["exec"]}


def query(mime):
    return subprocess.run(["xdg-mime", "query", "default", mime], capture_output=True, text=True).stdout.strip()


def terminal(all_):
    try: lines = (CONFIG / "xdg-terminals.list").read_text().split()
    except OSError: lines = []
    return next((l for l in lines if l in all_), "kitty.desktop" if "kitty.desktop" in all_ else "")


def command(app):
    return " ".join(shlex.quote(w) for w in shlex.split(app["exec"]) if not re.fullmatch(r"%[a-zA-Z]", w) and w != "@@" and w != "@@u")


def listing():
    all_, out = apps(), []
    for role, (name, icon, key, _) in ROLES.items():
        now = terminal(all_) if role == "terminal" else query(key)
        fits = [a for a in all_.values() if ("TerminalEmulator" in a["cats"] if role == "terminal" else key in a["types"]) and (not a["nodisplay"] or a["id"] == now)]
        out.append({"role": role, "name": name, "icon": icon, "now": now, "exec": command(all_[now]) if now in all_ else "",
            "apps": [{"id": a["id"], "name": a["name"], "icon": a["icon"]} for a in sorted(fits, key=lambda a: a["name"].lower())]})
    return out


def save(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    target = path.resolve()
    tmp = target.with_name(target.name + ".new")
    tmp.write_text(text, encoding="utf-8")
    os.replace(tmp, target)


def assign(role, app_id):
    all_ = apps()
    if role not in ROLES or app_id not in all_: sys.exit("Unknown role or app")
    app = all_[app_id]
    if role == "terminal":
        old = [l for l in ((CONFIG / "xdg-terminals.list").read_text().splitlines() if (CONFIG / "xdg-terminals.list").exists() else []) if l.strip() != app_id]
        save(CONFIG / "xdg-terminals.list", "\n".join([app_id] + old) + "\n")
    else:
        key, types = ROLES[role][2], ROLES[role][3]
        p = ini(LIST)
        if not p.has_section("Default Applications"): p.add_section("Default Applications")
        for t in types:
            # an app only gets what it says it can open
            if t == key or t in app["types"]: p.set("Default Applications", t, app_id)
        text = "".join(f"[{s}]\n" + "".join(f"{k}={v}\n" for k, v in p.items(s)) + "\n" for s in p.sections())
        save(LIST, text)
    if role in ("browser", "terminal", "files"):
        data = CONFIG / "hypr/apps-data.lua"
        # only what was chosen here; the rest keeps the choice in hypr/parts/common.lua
        now = dict(re.findall(r'(browser|terminal|files) = "((?:[^"\\]|\\.)*)"', data.read_text())) if data.exists() else {}
        now = {k: re.sub(r"\\(.)", r"\1", v) for k, v in now.items()}
        now[role] = command(app)
        q = lambda s: '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'
        save(data, "-- Written by Ararya Shell Settings > Default apps\nreturn { " + ", ".join(f"{k} = {q(v)}" for k, v in now.items() if v) + " }\n")
        subprocess.run(["hyprctl", "reload", "config-only"], capture_output=True)


if sys.argv[1:] == ["list"]: print(json.dumps(listing()))
elif len(sys.argv) == 4 and sys.argv[1] == "set": assign(*sys.argv[2:])
else: sys.exit(__doc__)
