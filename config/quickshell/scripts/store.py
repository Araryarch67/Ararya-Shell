#!/usr/bin/env python3
"""Apps from Arch, Flatpak (Flathub) and the AUR, for Ararya Store. Looking changes nothing; every answer is JSON.
  store.py front                      popular, on the rise and new
  store.py kind NAME [PAGE]           one shelf: game, graphics, office, ...
  store.py search WORDS...            in all three places at once
  store.py app own:NAME | [flatpak:ID] [arch:PACKAGE] [aur:PACKAGE]      everything about one app, and where it comes from
  store.py mine                       what is installed
  store.py fresh                      apps from GitHub that have a newer version, and those that still run in the old one
  store.py leave NAME                 quits such an app, so it can be opened again
  store.py goes PACKAGE               what leaves together with it, or why it has to stay
  store.py get flatpak|arch|own ID    installs. In a terminal, or a job of job.py
  store.py bring flatpak|arch ID      installs as a job, and says if it worked
  store.py drop flatpak|pacman|own ID [all]   removes, the same way; all = what a Flatpak app saved goes too"""
import hashlib, html, json, math, os, re, shutil, subprocess, sys, time, urllib.error, urllib.parse, urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HUB = os.environ.get("ARARYA_FLATHUB", "https://flathub.org/api/v2")
AUR = os.environ.get("ARARYA_AURWEB", "https://aur.archlinux.org/rpc/v5")
KEEP = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "ararya-shell/store"
MENUS = Path(os.environ.get("ARARYA_MENUS", "/usr/share/applications"))
SYNC = Path(os.environ.get("ARARYA_SYNC", "/var/lib/pacman/sync"))
KINDS = ["audiovideo", "development", "education", "game", "graphics", "healthfitness", "network", "office", "science", "system", "utility"]
PACK, ID = r"[a-z0-9@_+][a-z0-9@._+-]*", r"[A-Za-z_][\w-]*(\.[\w-]+){2,}"
# the computer or the shell does not start without these
GUARD = re.compile(r"base|base-devel|filesystem|glibc|systemd(-libs|-sysvcompat)?|pacman|sudo|polkit|bash|coreutils|util-linux|linux(-lts|-zen|-hardened)?|linux-firmware|mkinitcpio|dracut|grub|limine|refind|efibootmgr|networkmanager|iwd|wpa_supplicant"
                   r"|quickshell(-git)?|hyprland(-git)?|xdg-desktop-portal(-hyprland)?|pipewire(-pulse)?|wireplumber|python|qt6-(base|declarative|wayland|svg)|ttf-material-symbols-variable|sddm|greetd|mesa|nvidia(-open|-dkms|-open-dkms|-utils)?|ararya-shell|btrfs-progs|cryptsetup")
# known in Arch or the AUR under a name that cannot be guessed
ALSO = {"org.telegram.desktop": "telegram-desktop", "org.signal.Signal": "signal-desktop", "com.obsproject.Studio": "obs-studio", "org.libreoffice.LibreOffice": "libreoffice-fresh", "com.visualstudio.code": "visual-studio-code-bin", "com.vscodium.codium": "vscodium-bin",
        "com.heroicgameslauncher.hgl": "heroic-games-launcher-bin", "com.brave.Browser": "brave-bin", "org.onlyoffice.desktopeditors": "onlyoffice-bin", "com.spotify.Client": "spotify", "com.usebottles.bottles": "bottles", "net.davidotek.pupgui2": "protonup-qt", "io.mpv.Mpv": "mpv", "com.slack.Slack": "slack-desktop",
        "com.microsoft.Edge": "microsoft-edge-stable-bin", "org.gnome.Evince": "evince", "org.kde.dolphin": "dolphin", "com.github.tchx84.Flatseal": "flatseal", "org.qbittorrent.qBittorrent": "qbittorrent", "io.github.ungoogled_software.ungoogled_chromium": "ungoogled-chromium-bin"}
# programs that only exist for Windows: what people use instead
INSTEAD = [(r"(image|photo|picture)s? edit(or|ing)", "gimp krita", ""), (r"(ms|microsoft) ?office|\bword\b|excel|power ?point", "libreoffice", "Microsoft Office does not run here. These open and save the same files"), (r"photoshop|lightroom", "gimp krita darktable", "Adobe has no version for Linux. These come closest"),
           (r"illustrator|corel ?draw", "inkscape", "It has no version for Linux. This one draws in vectors as well"), (r"premiere|after ?effects|vegas|cap ?cut", "kdenlive shotcut", "It has no version for Linux. These cut video as well"), (r"notepad(\+\+)?", "notepadqq kate", "Notepad++ is only for Windows. These are close to it"),
           (r"win ?rar|7-?zip", "ark peazip", "Archives open with these"), (r"outlook", "thunderbird", "Outlook has no version for Linux. This one reads the same mail"), (r"i?tunes", "strawberry elisa", "iTunes is not made for Linux. These play your music"), (r"acrobat|adobe reader", "okular evince", "Adobe Reader is not made for Linux. These open PDF files")]
class Stop(Exception): pass
# by the same hand as Ararya Shell, from their releases on GitHub
RAW, API = os.environ.get("ARARYA_RAW", "https://raw.githubusercontent.com/Araryarch67"), os.environ.get("ARARYA_GITHUB", "https://api.github.com/repos/Araryarch67")
DATA = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share")
OWN = {
    "riflay": {"name": "Riflay", "repo": "Riflay", "note": "Your own music and YouTube Music in one player", "icon": "assets/icon/master-1024.png", "web": "https://www.riflay.my.id/", "license": "AGPL-3.0", "packs": ["riflay-bin", "riflay"], "asset": r"Riflay-linux-x86_64\.pkg\.tar\.zst", "find": "music player song lyrics youtube flac audio",
        "shots": [f"docs/screenshots/{n}.webp" for n in ("home", "fullscreen", "lyrics", "smart-playlists", "stats")], "about": "Brings the music on your computer and YouTube Music together in one library.\n\n\u2022  FLAC and other lossless music, untouched on devices that can\n\u2022  Lyrics that follow the song\n\u2022  Smart playlists, statistics and visualizers\n\u2022  Ararya Shell shows its song, lyrics and controls"},
    "donat": {"name": "Donat", "repo": "Donat", "note": "Saves videos, audio and photos from a link", "icon": "assets/brand/icon-256.png", "web": "https://github.com/Araryarch67/Donat", "license": "GPL-3.0", "packs": [], "asset": r"Donat-v[\d.]+-linux-x64", "find": "download downloader video audio photo converter compress pdf background tiktok instagram youtube",
        "shots": [f"assets/screenshots/{n}.png" for n in ("home", "tools", "profiles")], "about": "Paste a link and choose the quality. Everything happens on this computer, without an account.\n\n\u2022  Many links at once, and whole profiles\n\u2022  A gallery with albums for what you saved\n\u2022  Tools for pictures, video, audio and PDF, such as removing a background or making a file smaller\n\nVideo tools use FFmpeg. It looks for its own new versions."},
    "openklip": {"name": "OpenKlip", "repo": "OpenKlip", "branch": "master", "note": "Turns live streams into vertical clips, and posts them", "icon": "crates/core/assets/openklip.png", "web": "https://github.com/Araryarch67/OpenKlip", "license": "", "packs": [], "asset": r"OpenKlip-x86_64\.AppImage", "menu": "AudioVideo;Video;", "quit": "Keluar", "idle": "Jalankan sekarang", "find": "klip clip clips clipper video photo editor subtitle shorts reels stream live youtube facebook instagram tiktok animation post",
        "shots": [], "about": "Finds one whole moment in a live stream, cuts it into a vertical clip and posts it. The app is in Indonesian.\n\n\u2022  Clips from one YouTube address, or from channels you choose\n\u2022  Editors for video and photos, with subtitles, effects and transitions\n\u2022  Posts to YouTube, Facebook and Instagram. This is off until you turn it on\n\u2022  Claude and Codex can work with it\n\nIt needs FFmpeg. Only use videos you are allowed to use."}}


def run(*a, t=30):
    try: r = subprocess.run([str(x) for x in a], capture_output=True, text=True, errors="replace", timeout=t, stdin=subprocess.DEVNULL, env=dict(os.environ, LC_ALL="C", NO_COLOR="1"))
    except (OSError, subprocess.TimeoutExpired): return 1, "", ""
    return r.returncode, r.stdout, r.stderr
def lines(*a): return run(*a)[1].splitlines()
def fetch(url, ask=None, t=12):
    q = urllib.request.Request(url, json.dumps(ask).encode() if ask is not None else None, {"User-Agent": "Ararya-Shell", "Content-Type": "application/json"})
    with urllib.request.urlopen(q, timeout=t) as f: return json.loads(f.read(8_000_000))
def hub(path, ask=None): return fetch(f"{HUB}/{path}", ask)
ARCH = Path("/var/lib/pacman/local").is_dir()
def aur(kind, names): return [] if not ARCH else fetch(f"{AUR}/info?" + urllib.parse.urlencode([("arg[]", n) for n in names]) if kind == "info" else f"{AUR}/search/{urllib.parse.quote(names, safe='')}?by=name-desc").get("results") or []
def soft(f, *a, other=None):
    try: return f(*a)
    except (OSError, ValueError, KeyError, TypeError, AttributeError, Stop): return other
def together(*jobs):
    with ThreadPoolExecutor(len(jobs)) as p: return [x.result() for x in [p.submit(*(j if isinstance(j, tuple) else (j,))) for j in jobs]]
def secure(u): return u if isinstance(u, str) and re.match(r"https://", u) else ""


# ---- what is here
def packages(): return dict(x.split()[:2] for x in lines("pacman", "-Q") if " " in x)
def flats():
    l = [(x.split("\t") + [""] * 5)[:5] for x in lines("flatpak", "list", "--app", "--columns=application,name,version,size,installation")] if shutil.which("flatpak") else []
    return {f[0]: {"name": f[1] or f[0], "version": f[2], "size": weigh(f[3]), "user": f[4] == "user"} for f in l if f[0]}
def weigh(s):
    m = re.match(r"([\d.,]+)\s*([kKMG]?)", s.replace("\xa0", " ")); return int(float(m[1].replace(",", ".")) * {"": 1, "k": 1e3, "K": 1e3, "M": 1e6, "G": 1e9}[m[2]]) if m else 0
def heavy(s):
    m = re.match(r"([\d.]+) ([KMG]?)", s or ""); return int(float(m[1]) * {"": 1, "K": 1024, "M": 1024 ** 2, "G": 1024 ** 3}[m[2]]) if m else 0
def cards(text):
    """What pacman -Si and -Qi print, one dict for each package."""
    out, d, k = [], {}, ""
    for l in text.splitlines() + [""]:
        if not l.strip():
            if d: out.append(d)
            d = {}; continue
        m = re.match(r"(\S[^:]*?)\s*: (.*)", l)
        if m: k = m[1]; d[k] = m[2].strip()
        elif k: d[k] += " " + l.strip()
    return out
def entry(p):
    """Name, words and icon of a menu file; nothing for one that menus leave out."""
    d, inside = {}, False
    try:
        for l in p.read_text(errors="replace").splitlines():
            if l.startswith("["): inside = l.strip() == "[Desktop Entry]"
            elif inside and "=" in l: k, v = l.split("=", 1); d.setdefault(k.strip(), v.strip())
    except OSError: return None
    return d if d.get("Type", "Application") == "Application" and d.get("Name") and "true" not in (d.get("NoDisplay"), d.get("Hidden")) else None
def menus(which=None):
    """The package of every program in the menu: {package: (file, entry)}, the one that fits its name best."""
    got = {}
    files = [str(p) for p in sorted(MENUS.glob("*.desktop"))]
    for l in lines("pacman", "-Qo", *files) if files else []:
        m = re.match(r"(.+\.desktop) is owned by (\S+) ", l)
        if not m or which and m[2] not in which: continue
        e = entry(Path(m[1]))
        if not e: continue
        stem = Path(m[1]).stem; fit = (m[2].lower() in stem.lower(), -len(stem))
        if m[2] not in got or fit > got[m[2]][2]: got[m[2]] = (stem, e, fit)
    return got
def mine():
    menu, flat, away, wanted = together(menus, flats, (lines, "pacman", "-Qmq"), (lines, "pacman", "-Qeq")); away = set(away); out = []
    tools = [p for p in wanted if p not in menu]
    for c in cards(run("pacman", "-Qi", *menu, *tools)[1]) if menu or tools else []:
        n = c["Name"]; stem, e, _ = menu.get(n, ("", {}, 0)); need = [] if c.get("Required By", "None") == "None" else c["Required By"].split()
        out.append({"key": ("aur:" if n in away else "arch:") + n, "name": e.get("Name", n), "note": e.get("Comment") or c.get("Description", ""), "look": e.get("Icon", ""), "from": "aur" if n in away else "arch", "id": n, "version": c.get("Version", ""), "size": heavy(c.get("Installed Size")),
                    "open": stem, "window": n in menu, "needed": need[:4],  "stays": bool(GUARD.fullmatch(n)), "time": when(c.get("Install Date"))})
    for i, o in OWN.items():
        a = next((a for a in out if a["id"] in o["packs"]), None)
        if a: a.update(key="own:" + i)
        elif not o["packs"] and nest(i).is_file(): out.append({"key": "own:" + i, "name": o["name"], "note": o["note"], "look": str(nest(i).parent / f"{i}.png"), "id": i, "version": held(i)[0], "size": nest(i).stat().st_size, "open": i, "window": True, "needed": [], "stays": False, "time": int(nest(i).stat().st_mtime)})
        if a or not o["packs"] and nest(i).is_file(): (a or out[-1])["from"] = "own"
    out += [{"key": "flatpak:" + i, "name": f["name"], "note": "", "look": i, "from": "flatpak", "id": i, "version": f["version"], "size": f["size"], "open": i, "window": True, "needed": [], "stays": False, "time": 0} for i, f in flat.items()]
    return {"apps": sorted(out, key=lambda a: a["name"].lower())}
def when(s):
    for f in ("%a %b %d %H:%M:%S %Y", "%a %d %b %Y %I:%M:%S %p %Z"):
        try: return int(time.mktime(time.strptime(s or "", f)))
        except ValueError: pass
    return 0


# ---- from GitHub
def raw(i, path): return f"{RAW}/{OWN[i]['repo']}/{OWN[i].get('branch', 'main')}/{path}"
def nest(i): return DATA / "ararya/apps" / i / OWN[i]["name"]
def owned(i, pk):
    """The package it is in, or the file, when it is here."""
    return next((p for p in OWN[i]["packs"] if p in pk), "") or (str(nest(i)) if not OWN[i]["packs"] and nest(i).is_file() else "")
def tiles(pk): return [{"id": "own:" + i, "key": "own:" + i, "own": i, "flat": "", "arch": "", "aur": "", "name": o["name"], "note": o["note"], "icon": raw(i, o["icon"]), "by": "Ararya", "sure": False, "gets": 0, "here": "own" if owned(i, pk) else ""} for i, o in OWN.items()]
def newest(i):
    """The latest release: its version, and the file with its address, size and checksum."""
    d = fetch(f"{API}/{OWN[i]['repo']}/releases/latest"); a = next((a for a in d.get("assets") or [] if re.fullmatch(OWN[i]["asset"], a["name"])), None)
    if not a: raise Stop("The newest release has nothing for this computer")
    return {"version": str(d.get("tag_name", "")).removeprefix("v"), "url": a["browser_download_url"], "size": a.get("size") or 0, "sum": str(a.get("digest") or "").removeprefix("sha256:"), "changes": (d.get("body") or "")[:3000]}
def latest(i): return save("own-" + i, newest(i))
def note(i): return nest(i).parent / f"{i}.version"
def held(i, new=None):
    """The version of the file that is here, and the newer one there is. The file itself decides: an app may have renewed itself."""
    s = summed(nest(i))
    try: v, was = note(i).read_text().split()
    except (OSError, ValueError): v = was = ""
    if new and s == new["sum"]: return new["version"], ""
    return v if s == was else "", new["version"] if new and new["sum"] else ""
def fresh():
    """Asks GitHub itself, not what was kept."""
    here = [i for i, o in OWN.items() if not o["packs"] and nest(i).is_file()]; l, mute = [], []
    for i, new in zip(here, together(*((soft, latest, i) for i in here)) if here else []):
        if not new: mute.append(OWN[i]["name"]); continue
        v, more = held(i, new)
        if more: l.append({"id": i, "name": OWN[i]["name"], "old": v or "older", "new": more, "size": new["size"]})
    return {"apps": l, "old": [{"id": i, "name": OWN[i]["name"], "quits": "quit" in OWN[i]} for i in here if inside(i)[1]], "trouble": f"GitHub did not answer about {' and '.join(mute)}" if mute else ""}
def shown(i, path):
    """Qt has no WebP of its own, so such a picture is changed once and kept."""
    at = raw(i, path)
    if not path.endswith(".webp"): return at
    f = KEEP / f"{i}-{Path(path).stem}.png"
    if not f.is_file():
        KEEP.mkdir(parents=True, exist_ok=True); w, new = f.with_suffix(".webp"), f.with_suffix(".new.png")
        with urllib.request.urlopen(at, timeout=12) as r: w.write_bytes(r.read(8_000_000))
        c = run("ffmpeg", "-loglevel", "error", "-y", "-i", w, new)[0]; w.unlink()
        if c: raise ValueError(path)
        new.replace(f)
    return f"file://{f}"
def page(i):
    o = OWN.get(i)
    if not o: raise Stop("That is not the name of an app")
    pk, new = together(packages, (soft, lambda: kept("own-" + i, lambda: newest(i), 1 / 6))); at = owned(i, pk); new = new or {}
    v, more = (pk[at], "") if at in pk else held(i, new) if at else (new.get("version", ""), "")
    size = heavy((cards(run("pacman", "-Qi", at)[1]) or [{}])[0].get("Installed Size")) if at in pk else nest(i).stat().st_size if at else new.get("size", 0) if not o["packs"] else 0
    src = {"from": "own", "id": i, "pack": at if at in pk else "", "version": v, "newer": more, "download": new.get("size", 0), "size": size, "note": "", "have": "yes" if at else "", "open": i if at else "", "stays": False, "stale": bool(at) and at not in pk and bool(inside(i)[1]), "quits": "quit" in o}
    d = {"name": o["name"], "note": o["note"], "about": o["about"], "icon": raw(i, o["icon"]), "by": "Ararya, who makes this shell", "license": o["license"], "free": bool(o["license"]), "web": o["web"], "sure": False, "shots": [], "changes": "", "sources": [src], "helper": "", "trouble": "" if new else "GitHub did not answer", "key": "own:" + i}
    yield d                            # the pictures may take a moment
    if o["shots"]: yield d | {"shots": [{"small": p, "big": p, "ratio": 1.6} for p in together(*((soft, shown, i, p) for p in o["shots"])) if p]}
def summed(f):
    with open(f, "rb") as h: return hashlib.file_digest(h, "sha256").hexdigest()
def settle(i):
    """A program that is one file: into your home folder, with its place in the menu. Needs no password."""
    o, to = OWN[i], nest(i); new = latest(i)
    if os.uname().machine != "x86_64": raise Stop("There is none for this kind of processor")
    if not re.fullmatch(r"[0-9a-f]{64}", new["sum"]): raise Stop("GitHub gave no checksum for it, so it was not installed")
    to.parent.mkdir(parents=True, exist_ok=True); part = to.with_suffix(".part")
    if shutil.disk_usage(to.parent).free < 2 * new["size"]: raise Stop("There is not enough room on the disk")
    print(f":: Getting {o['name']} {new['version']}", flush=True)
    try:
        if step("curl", "-fL", "--proto", "=https,http" if API.startswith("http://127.") else "=https", "--retry", "2", "-#", "-o", str(part), "--", new["url"]): raise Stop("The download did not work. Are you online?")
        if summed(part) != new["sum"]: raise Stop("The file does not match its checksum, so it was not installed")
        print("The checksum is right", flush=True); part.chmod(0o755); part.replace(to); note(i).write_text(f"{new['version']} {new['sum']}\n")
    finally: part.unlink(missing_ok=True)
    pic = to.parent / f"{i}.png"
    try:
        with urllib.request.urlopen(raw(i, o["icon"]), timeout=15) as r: pic.write_bytes(r.read(3_000_000))
    except OSError: pass
    m = DATA / f"applications/{i}.desktop"; m.parent.mkdir(parents=True, exist_ok=True); esc = str(to).replace("\\", "\\\\").replace('"', '\\"').replace("%", "%%")
    # an AppImage opens itself with FUSE. Without that it can still unpack itself at every start
    env = "env APPIMAGE_EXTRACT_AND_RUN=1 " if new["url"].endswith(".AppImage") and not (shutil.which("fusermount3") or shutil.which("fusermount")) else ""
    m.write_text(f"[Desktop Entry]\nType=Application\nName={o['name']}\nComment={o['note']}\nExec={env}\"{esc}\"\nIcon={pic if pic.is_file() else 'folder-download'}\nCategories={o.get('menu', 'Network;')}\nX-Ararya-Store={i}\n"); print(f"{o['name']} is in the launcher")
    if inside(i)[1]: print(f"{o['name']} is still open in its old version. Quit it, also from the tray, and open it again")
    return 0
def inside(i):
    """What runs of it, and which of that still comes from a file that was replaced. As the tools of an AI (mcp) it has no window."""
    at, all, old = str(nest(i)), [], []
    try: now = nest(i).stat().st_ino
    except OSError: return [], []
    for p in Path("/proc").glob("[0-9]*"):
        try:
            if p.stat().st_uid != os.getuid(): continue
            here = os.readlink(p / "exe").startswith(at)
            if not here and f"APPIMAGE={at}".encode() not in (p / "environ").read_bytes().split(b"\0"): continue
            if b"mcp" in (p / "cmdline").read_bytes().split(b"\0"): continue
            all.append(int(p.name))
            if here and (p / "exe").stat().st_ino != now: old.append(int(p.name))
        except OSError: pass
    return all, old
def leave(i):
    """Quits it the way you would: through its menu in the tray. Never while it works on something."""
    o = OWN.get(i) or {}
    if "quit" not in o: raise Stop("Close it yourself, and open it again")
    all, old = inside(i)
    if not old: return {"done": True}
    import gi
    from gi.repository import Gio, GLib
    bus = Gio.bus_get_sync(Gio.BusType.SESSION)
    def call(to, path, face, what, args=None): return bus.call_sync(to, path, face, what, args, None, 0, 4000, None).unpack()
    main = ("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus"); found = None
    for n in call(*main, "ListNames")[0]:
        try:
            if not n.startswith(":") or call(*main, "GetConnectionUnixProcessID", GLib.Variant("(s)", (n,)))[0] not in all: continue
            m = call(n, "/StatusNotifierItem", "org.freedesktop.DBus.Properties", "Get", GLib.Variant("(ss)", ("org.kde.StatusNotifierItem", "Menu")))[0]
            found = n, m, {k[1].get("label", "").replace("_", ""): (k[0], k[1].get("enabled", True)) for k in call(n, m, "com.canonical.dbusmenu", "GetLayout", GLib.Variant("(iias)", (0, -1, [])))[1][2]}; break
        except GLib.Error: pass
    if not found or o["quit"] not in found[2]: raise Stop(f"{o['name']} has no menu in the tray. Quit it yourself, and open it again")
    # this entry is grey as long as it has something to do
    if not found[2].get(o["idle"], (0, False))[1] or any(int(c) not in all for p in all for c in lines("pgrep", "-P", p)): raise Stop(f"{o['name']} is working on something. Try again when it is done")
    try: call(found[0], found[1], "com.canonical.dbusmenu", "Event", GLib.Variant("(isvu)", (found[2][o["quit"]][0], "clicked", GLib.Variant("s", ""), 0)))
    except GLib.Error: pass            # gone before it answered
    for _ in range(40):
        if not inside(i)[1]: return {"done": True}
        time.sleep(0.25)
    raise Stop(f"{o['name']} did not quit. It may be asking you something")
def unsettle(i):
    m = DATA / f"applications/{i}.desktop"
    if m.is_file() and f"X-Ararya-Store={i}" in m.read_text(errors="replace"): m.unlink()
    for f in (nest(i), nest(i).with_suffix(".old"), nest(i).parent / f"{i}.png", note(i)): f.unlink(missing_ok=True)
    try: nest(i).parent.rmdir()
    except OSError: pass
    print("Removed. What it saved is still there"); return 0


# ---- the shelves
def slug(s): return re.sub(r"[^a-z0-9+]+", "-", s.lower()).strip("-")
def names(i, name):
    """What the package of a Flathub app is probably called."""
    last = i.split(".")[-1].lower(); s = slug(name)
    l = [ALSO.get(i), s, s.replace("-", ""), *([] if last in ("desktop", "client", "app", "studio", "browser", "launcher", "hgl", "code", "player", "gui", "main", "linux") else [last])]
    return list(dict.fromkeys(x for x in l if x and re.fullmatch(PACK, x)))
def twin(i, name, there): return next((n + end for n in names(i, name) for end in ("", "-desktop") if n + end in there), "")
def card(h): return {"flat": h["app_id"], "arch": "", "aur": "", "name": h.get("name") or h["app_id"], "note": re.sub(r"\s+", " ", h.get("summary") or ""), "icon": secure(h.get("icon")), "by": h.get("developer_name") or "", "sure": bool(h.get("verification_verified")), "gets": h.get("installs_last_month") or 0, "words": h.get("keywords") or []}
def shelf(path): return [card(h) for h in hub(path)["hits"] if h.get("app_id") and h.get("type") in (None, "desktop-application", "desktop", "console-application")]
def mark(l, have=None, there=None):
    """Which of them are here, and which Arch has too."""
    pk, fl = have or together(packages, flats); there = there if there is not None else set(lines("pacman", "-Slq"))
    for a in l:
        if a["flat"] and not a["arch"]: a["arch"] = twin(a["flat"], a["name"], there)
        a["here"] = "flatpak" if a["flat"] in fl else "arch" if a["arch"] and a["arch"] in pk else "aur" if a["aur"] and a["aur"] in pk else ""
        if not a["here"] and a["flat"] and not a["arch"] and (n := next((n for n in names(a["flat"], a["name"]) for n in (n, n + "-bin", n + "-desktop") if n in pk), "")): a["aur"], a["here"] = n, "aur"
        a["id"] = a["flat"] or a["arch"] or a["aur"]; a["key"] = " ".join(f"{k}:{a[f]}" for k, f in (("flatpak", "flat"), ("arch", "arch"), ("aur", "aur")) if a[f]); a.pop("words", None)
    return l
def save(name, new):
    f = KEEP / f"{name}.json"; KEEP.mkdir(parents=True, exist_ok=True); t = f.with_suffix(f".{os.getpid()}"); t.write_text(json.dumps(new)); t.replace(f); return new
def kept(name, make, hours=12):
    f = KEEP / f"{name}.json"
    try: old = json.loads(f.read_text())
    except (OSError, ValueError): old = None
    if old and time.time() - f.stat().st_mtime < hours * 3600: return old
    try: new = make()
    except (OSError, ValueError, KeyError, TypeError):
        if old: return old
        raise Stop("Flathub did not answer. Is the internet on?")
    return save(name, new)
def age():
    try: return int((time.time() - max(f.stat().st_mtime for f in SYNC.glob("*.db"))) / 86400)
    except (OSError, ValueError): return 0
def helper(): return next((h for h in ("yay", "paru") if shutil.which(h)), "")
def front():
    d = kept("front", lambda: dict(zip(("popular", "rising", "new"), together((shelf, "collection/popular?page=1&per_page=24"), (shelf, "collection/trending?page=1&per_page=12"), (shelf, "collection/recently-added?page=1&per_page=12")))))
    have, there = together(packages, flats), set(lines("pacman", "-Slq"))
    return {k: mark(v, have, there) for k, v in d.items()} | {"own": tiles(have[0]), "age": age(), "helper": helper()}
def kind(name, page="1"):
    if name not in KINDS or not page.isdigit(): raise Stop("There is: " + ", ".join(KINDS))
    return {"apps": mark(kept(f"{name}-{page}", lambda: shelf(f"collection/category/{name}?page={page}&per_page=48")))}


# ---- looking for something
DULL = re.compile(r"lib.*|.*-(docs?|i18n.*|help-.*|devel|headers|debug|common|data|l10n.*|langpack.*|spell.*)|(python|haskell|perl|ruby|lua\d*|nodejs|ocaml|r|php|rust|golang|gnome-shell-extension|texlive|aspell|hunspell|ttf|otf|firefox-i18n|thunderbird-i18n)-.*")
def rank(q, name, note, words=()):
    n, s = name.lower(), slug(name); ws = q.split()
    if n == q or s == slug(q): return 100
    if n.startswith(q): return 70
    if all(re.search(rf"(^|[^a-z0-9]){re.escape(w)}", n) for w in ws): return 55 if len(ws) == 1 else 35
    if all(w in n for w in ws): return 40 if len(ws) == 1 else 28
    if q in [str(w).lower() for w in words]: return 38
    if all(re.search(rf"(^|[^a-z0-9]){re.escape(w)}", n + " " + note.lower()) for w in ws): return 20
    return 0
def in_arch(q):
    out = []
    l = run("pacman", "-Ss", "--", *(re.sub(r"([.^$*+?()\[\]{}|\\])", r"\\\1", w) for w in q.split()), t=90)[1].splitlines()
    for a, b in zip(l[::2], l[1::2]):
        m = re.match(r"([\w-]+)/(\S+) ", a)
        if m: out.append((m[2], b.strip(), m[1]))
    return out
def search(q):
    """The answer grows: Arch is on this computer, the other two are not."""
    q = re.sub(r"\s+", " ", q).strip().lower()[:80]
    if len(q) < 2: yield {"apps": [], "hint": "", "trouble": [], "more": False}; return
    hint, more = next(((h, m.split()) for r, m, h in INSTEAD if re.fullmatch(rf".*({r}).*", q)), ("", []))
    def flathub():
        find = lambda w: hub("search?page=1&per_page=30", {"query": w})["hits"]; first, *rest = together((soft, find, q), *((soft, find, w) for w in more)); swap = []
        for w, l in zip(more, rest): swap += [card(h) | {"score": 200} for h in l or [] if h.get("app_id") and w in h["app_id"].lower() + slug(h.get("name") or "")][:1]
        return None if first is None else swap + [card(h) for h in first if h.get("app_id")]
    with ThreadPoolExecutor(2) as p:
        one, two = p.submit(flathub), p.submit(soft, aur, "search", q); here = together((in_arch, q), packages, flats, lambda: set(lines("pacman", "-Slq"))); told = False
        for part in (one, two, None):
            if part and not part.done():
                if not told or part is two: yield sift(q, here, one.result() if part is two else [], []) | {"hint": hint, "trouble": [], "more": True}; told = True
                part.result()
    got, web = one.result(), two.result()
    yield sift(q, here, got or [], web or []) | {"hint": hint, "trouble": [n for n, v in (("Flathub", got), ("The AUR", web)) if v is None], "more": False}
def sift(q, here, got, web):
    arch, have, fl, there = here; out, seen = [], {}
    for a in got:
        a = dict(a)
        if a["flat"] in seen: continue
        a.setdefault("score", rank(q, a["name"], a["note"], a["words"]) or (8 if len(got) < 12 else 0)); a["score"] += min(45, 9 * math.log10(1 + a["gets"])); a["arch"] = twin(a["flat"], a["name"], there); seen[a["flat"]] = a
        if a["arch"]: seen[a["arch"]] = a
        for n in names(a["flat"], a["name"]): seen.setdefault("~" + n, a)
        out.append(a)
    if any(a["score"] >= 38 for a in out): out = [a for a in out if a["score"] >= 25 or rank(q, a["name"], a["note"])]
    plain = lambda n, note, **k: {"flat": "", "arch": "", "aur": "", "name": n, "note": note, "icon": "", "by": "", "sure": False, "gets": 0} | k
    for a in tiles(have):
        s = rank(q, a["name"], a["note"], OWN[a["own"]]["find"].split()) or (20 if all(w in OWN[a["own"]]["find"].split() for w in q.split()) else 0)
        if s: out.append(a | {"score": s + 12})
        seen.update({p: a for p in OWN[a["own"]]["packs"]})
    for n, note, _ in arch:
        if n in seen or DULL.fullmatch(n) and not DULL.fullmatch(q) and n != q: continue
        s = rank(q, n, note)
        if s: seen[n] = a = plain(n, note, arch=n, score=s + 9); out.append(a)
    best = {}
    for p in web:
        k = re.sub(r"-(bin|git|appimage|nightly|beta|electron|stable)$", "", p["Name"]); at = p.get("Popularity") or 0
        if k not in best or at > (best[k].get("Popularity") or 0): best[k] = p
    for k, p in best.items():
        if k in seen or p["Name"] in there: continue
        if "~" + k in seen:
            a = seen["~" + k]; a["aur"] = a["aur"] or (p["Name"] if not a["arch"] else ""); continue
        s = rank(q, k, p.get("Description") or "")
        if s and ((p.get("NumVotes") or 0) >= 5 or s >= 55) and not DULL.fullmatch(k): out.append(plain(k, p.get("Description") or "", aur=p["Name"], score=s - 12 + min(14, (p.get("Popularity") or 0) * 3)))
    out.sort(key=lambda a: -a["score"]); out = out[:60]; mark([a for a in out if "own" not in a], (have, fl), there); return {"apps": out}


# ---- everything about one
def words(s):
    s = re.sub(r"\s+", " ", s or ""); s = re.sub(r"<li[^>]*>\s*", "\n\u2022  ", s); s = re.sub(r"</?(p|ul|ol|br|h\d)[^>]*>", "\n", s); return re.sub(r"\n{3,}", "\n\n", re.sub(r" *\n *", "\n", html.unescape(re.sub(r"<[^>]+>", "", s)))).strip()[:4000]
def may(m):
    """What a Flatpak app is allowed, in words; the wide ones first."""
    p = (m or {}).get("permissions") or {}; files = [str(f).split(":")[0] + (":ro" if str(f).endswith(":ro") else "") for f in p.get("filesystems") or [] if not str(f).startswith("!")]; out = []
    if any(f in ("host", "home", "~") for f in files): out.append({"icon": "folder_open", "text": "All your files", "wide": True})
    elif any(f in ("host:ro", "home:ro") for f in files): out.append({"icon": "folder_open", "text": "Reads all your files", "wide": True})
    elif some := [f[4:].split("/")[0].removesuffix(":ro").capitalize() for f in files if f.startswith("xdg-") and not f.startswith(("xdg-config", "xdg-run", "xdg-data", "xdg-cache"))]: out.append({"icon": "folder", "text": "Your folders: " + ", ".join(dict.fromkeys(some)), "wide": False})
    if "org.freedesktop.Flatpak" in ((p.get("session-bus") or {}).get("talk") or []): out.append({"icon": "terminal", "text": "Runs programs outside its box", "wide": True})
    if "all" in (p.get("devices") or []): out.append({"icon": "usb", "text": "Camera, gamepads and other devices", "wide": False})
    if "network" in (p.get("shared") or []): out.append({"icon": "language", "text": "The internet", "wide": False})
    return out or [{"icon": "lock", "text": "Nothing outside its box", "wide": False}]
def from_flat(i):
    about, s = together((soft, hub, f"appstream/{i}"), (soft, hub, f"summary/{i}"))
    if not about: raise Stop("Flathub did not answer, or does not know this app")
    pics = []
    for p in about.get("screenshots") or []:
        sizes = sorted((int(x["width"]), int(x["height"]), secure(x.get("src"))) for x in p.get("sizes") or [] if str(x.get("width")).isdigit() and str(x.get("height")).isdigit() and secure(x.get("src")))
        if sizes: big = next((x for x in sizes if x[0] >= 1000), sizes[-1]); pics.append({"small": next((x for x in sizes if x[0] >= 600), sizes[-1])[2], "big": big[2], "ratio": round(big[0] / max(1, big[1]), 3)})
    rel = (about.get("releases") or [{}])[0]; v = about.get("metadata") or {}; s = s or {}; meta = s.get("metadata") or {}
    return {"name": about.get("name") or i, "note": about.get("summary") or "", "about": words(about.get("description")), "icon": secure(about.get("icon")), "by": about.get("developer_name") or "", "license": "" if str(about.get("project_license") or "").startswith("LicenseRef") else str(about.get("project_license") or "")[:60], "free": bool(about.get("is_free_license")),
            "web": secure((about.get("urls") or {}).get("homepage")), "sure": bool(v.get("flathub::verification::verified")), "shots": pics[:8], "changes": words(rel.get("description"))[:900]}, \
           {"from": "flatpak", "id": i, "version": rel.get("version") or "", "download": s.get("download_size") or 0, "size": s.get("installed_size") or 0, "runtime": meta.get("runtimeName") or "", "runtimeSize": meta.get("runtimeInstalledSize") or 0, "runtimeId": meta.get("runtime") or "", "may": may(meta), "old": bool(about.get("is_eol")), "note": ""}
def from_arch(n):
    c = cards(run("pacman", "-Si", "--", n)[1])
    if not c: return None
    c = c[0]; r = run("pacman", "-S", "--print", "--print-format", "%n %s", "--", n); l = [x.split() for x in r[1].splitlines() if re.fullmatch(r"\S+ \d+", x)]
    return {"from": "arch", "id": n, "version": c.get("Version", ""), "download": sum(int(x[1]) for x in l) if l else heavy(c.get("Download Size")), "size": heavy(c.get("Installed Size")), "with": len([x for x in l if x[0] != n]), "repo": c.get("Repository", ""), "note": c.get("Description", ""), "web": secure(c.get("URL")), "license": c.get("Licenses", "")[:60]}
def from_aur(l, asked):
    got = {p["Name"]: p for p in aur("info", l)}
    p = got.get(asked) or max(got.values(), key=lambda p: p.get("Popularity") or 0, default=None)
    return p and {"from": "aur", "id": p["Name"], "version": p.get("Version", ""), "download": 0, "size": 0, "votes": p.get("NumVotes") or 0, "changed": p.get("LastModified") or 0, "old": bool(p.get("OutOfDate")), "keeper": p.get("Maintainer") or "", "note": p.get("Description") or "", "web": secure(p.get("URL")), "license": ", ".join(p.get("License") or [])[:60]}
def app(*keys):
    if len(keys) == 1 and keys[0].startswith("own:"): return page(keys[0][4:])
    k = {}
    for x in keys:
        w, _, i = x.partition(":")
        if w not in ("flatpak", "arch", "aur") or not re.fullmatch(ID if w == "flatpak" else PACK, i): raise Stop("That is not the name of an app")
        k[w] = i
    if not k: raise Stop("Which app?")
    about, src, trouble = {}, [], ""
    if "flatpak" not in k:             # the same app at Flathub has pictures and a description
        n = k.get("arch") or re.sub(r"-(bin|git)$", "", k["aur"])
        hit = next((h["app_id"] for h in soft(lambda: hub("search?page=1&per_page=8", {"query": n})["hits"], other=[]) if h.get("app_id") and n in [x + e for x in names(h["app_id"], h.get("name") or "") for e in ("", "-desktop")]), "")
        if hit: k = {"flatpak": hit} | k
    if "flatpak" in k:
        try: about, s = from_flat(k["flatpak"]); src.append(s)
        except Stop as e: trouble = str(e)
    if "arch" not in k and about and (t := twin(k["flatpak"], about["name"], set(lines("pacman", "-Slq")))): k["arch"] = t
    guess = [k["aur"]] if "aur" in k else [n + e for n in names(k["flatpak"], about["name"]) for e in ("", "-bin")] if about and "arch" not in k else []
    a, b, pk, fl = together((from_arch, k["arch"]) if "arch" in k else (lambda: None), (soft, from_aur, guess, k.get("aur", "")) if guess else (lambda: None), packages, flats)
    src = [s for s in (a, *src, b) if s]
    one = src[0] if src else {}
    if not src and not (k.get("aur") in pk or k.get("arch") in pk or k.get("flatpak") in fl): raise Stop(trouble or "Nobody has this app any more")
    if not src: one = {"from": next(iter(k)), "id": next(iter(k.values()))}; src = [one | {"version": pk.get(one["id"]) or fl.get(one["id"], {}).get("version", ""), "download": 0, "size": 0, "note": ""}]
    for s in src:
        s["have"] = fl.get(s["id"], {}).get("version", "") or "yes" if s["from"] == "flatpak" and s["id"] in fl else pk.get(s["id"], "") if s["from"] != "flatpak" else ""; s["open"] = ""
        if s["have"]: s["open"] = s["id"] if s["from"] == "flatpak" else menus({s["id"]}).get(s["id"], ("",))[0]; s["stays"] = bool(GUARD.fullmatch(s["id"]))
    if shutil.which("flatpak"):
        for s in src:
            if s.get("runtimeId"): s["runtimeHere"] = run("flatpak", "info", "runtime/" + s["runtimeId"])[0] == 0
    return {"name": one["id"], "note": one.get("note", ""), "about": "", "icon": "", "by": "", "license": one.get("license", ""), "free": True, "web": one.get("web", ""), "sure": False, "shots": [], "changes": ""} | about | {"sources": src, "helper": helper(), "trouble": trouble, "key": " ".join(f"{w}:{i}" for w, i in k.items())}
def goes(n):
    """What pacman would take away together with a package."""
    if n.startswith("flatpak:") and re.fullmatch(ID, n[8:]): return {"stays": "", "goes": [], "size": flats().get(n[8:], {}).get("size", 0), "saved": saved(n[8:])}
    if not re.fullmatch(PACK, n): raise Stop("That is not the name of a package")
    if GUARD.fullmatch(n): return {"stays": "This computer, or Ararya Shell, does not work without it", "goes": [], "size": 0}
    c, o, e = run("pacman", "-Rs", "--print", "--print-format", "%n %s", "--", n)
    if c:
        need = list(dict.fromkeys(re.findall(r"required by (\S+)", o + e))); return {"stays": "Other programs need it: " + ", ".join(need[:5]) if need else "It is not installed" if "not found" in e else "pacman can not remove it: " + (e.strip().splitlines() or [""])[-1][:160], "goes": [], "size": 0}
    l = [x.split() for x in o.splitlines() if re.fullmatch(r"\S+ \d+", x)]; bad = [x[0] for x in l if GUARD.fullmatch(x[0])]
    return {"stays": f"{bad[0]} would go with it, and this computer needs that" if bad else "", "goes": [x[0] for x in l if x[0] != n], "size": sum(int(x[1]) for x in l)}


# ---- in a job
def step(*a): return subprocess.run(a).returncode
def get(w, i):
    if w == "arch" and re.fullmatch(PACK, i): return step("sudo", "pacman", "-S", "--needed", "--", i)
    if w == "own" and i in OWN: return step("bash", str(Path(__file__).resolve().parent / "riflay.sh"), "install") if i == "riflay" else settle(i)
    if w != "flatpak" or not re.fullmatch(ID, i): raise Stop("There is: get flatpak ID, get arch PACKAGE, get own NAME")
    if not shutil.which("flatpak"):
        print(":: Flatpak comes first", flush=True)
        if step("sudo", "pacman", "-S", "--needed", "--", "flatpak"): return 1
    if "flathub" not in lines("flatpak", "remotes", "--columns=name"):
        print(":: Adding Flathub, where the apps are", flush=True)
        if step("flatpak", "remote-add", "--if-not-exists", "flathub", "https://dl.flathub.org/repo/flathub.flatpakrepo"): return 1
    return step("flatpak", "install", "-y", "flathub", i)
def bring(w, i):
    """For the assistant: a job like any other, seen in every window, and whether it worked."""
    if w not in ("arch", "flatpak") or not re.fullmatch(PACK if w == "arch" else ID, i): raise Stop("Name it as arch:PACKAGE or flatpak:ID. What the AUR has is installed by hand, in Ararya Store")
    here = Path(__file__).resolve().parent; job = {"title": i, "cmd": ["python3", "-I", str(here / "store.py"), "get", w, i], "tag": "store", "only": ["pacman"]}
    step("python3", "-I", str(here / "job.py"), "start", json.dumps(job))
    if i not in (packages() if w == "arch" else flats()): raise Stop("It was not installed. Ararya Store shows why")
    return {"done": True}
def saved(i):
    """What a Flatpak app keeps of its own: settings, games, logins"""
    d = Path.home() / ".var/app" / i
    try: return sum(f.lstat().st_blocks * 512 for f in d.rglob("*")) if d.is_dir() and not d.is_symlink() else 0
    except OSError: return 0
def drop(w, i, all=""):
    if w == "flatpak" and re.fullmatch(ID, i): return step("flatpak", "uninstall", "-y", *(["--delete-data"] if all == "all" else []), i)
    if w == "own" and i in OWN and not OWN[i]["packs"]: return unsettle(i)
    if w != "pacman": raise Stop("There is: drop flatpak ID, drop pacman PACKAGE")
    if s := goes(i)["stays"]: raise Stop(s)            # looked at again, right before
    return step("sudo", "pacman", "-Rs", "--noconfirm", "--", i)


def main():
    w, *a = sys.argv[1:] or [""]
    if w == "get" and len(a) == 2 or w == "drop" and len(a) in (2, 3):
        try: return (get if w == "get" else drop)(*a)
        except Stop as e: print(e); return 1
    f = {"front": front, "kind": kind, "mine": mine, "fresh": fresh, "leave": leave, "app": app, "goes": goes, "bring": bring, "search": lambda *a: search(" ".join(a[1:] if a[:1] == ("--",) else a))}.get(w)
    if not f: sys.exit(__doc__)
    try:
        d = f(*a)
        for x in [d] if isinstance(d, dict) else d: print(json.dumps(x), flush=True)
    except Stop as e: print(json.dumps({"error": str(e)})); return 1
    except TypeError: sys.exit(__doc__)
if __name__ == "__main__": sys.exit(main())
