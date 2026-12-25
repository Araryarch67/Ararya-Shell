#!/usr/bin/env python3
"""The mouse cursor: list | set NAME SIZE | start

The choice goes to Hyprland, to GTK and Firefox (gsettings), and to everything else as the theme "default".
"""
import hashlib, json, os, re, shutil, struct, subprocess, sys, tarfile, tempfile, urllib.request, zlib
from pathlib import Path

HOME = Path.home()
HYPR = Path(os.environ.get("ARARYA_HYPR") or HOME / ".config/hypr")
MINE = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share") / "icons"
CACHE = Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache") / "ararya/cursors"
ASSETS = Path(__file__).resolve().parent.parent / "assets/cursors"
DATA = HYPR / "cursor-data.lua"
FIRST = "Bibata-Modern-Ice"
WEB = os.environ.get("ARARYA_CURSORS", "https://github.com/ful1e5/Bibata_Cursor/releases/download/v2.0.7")
MORE = {        # Bibata 2.0.7 by Abdulkaiz Khatri, GPL-3.0
    "Bibata-Modern-Ice": "a68cae60c4dc706350e194ebc91c5fe48bc7bc9d59e119555834a2a7ee5078ef",
    "Bibata-Modern-Classic": "7d3495864e5bbef02f5e77de760b2905903b63c71495a78ef6306d19a3b556d8",
    "Bibata-Modern-Amber": "58b7ac00ed3cb45acb6b917cb9807a553873f1cca5c91348c4abaebe638e5884",
    "Bibata-Original-Ice": "c96ec7515179cadcefa30f7aefd449830e4e0ab878ee13afbc96aa5906692916",
    "Bibata-Original-Classic": "158b2e7e1b7f6d0eec1af80a93172960dd083b652fef7589575ee984673cc468",
    "Bibata-Original-Amber": "989701009bff90d6ff63f611e7e7c986bdec1850f3852d0fad3d16b483936ea3",
}


class Bad(Exception):
    pass


def run(*a):
    try: return subprocess.run(a, capture_output=True, text=True, timeout=5, stdin=subprocess.DEVNULL).stdout.strip()
    except (OSError, subprocess.SubprocessError): return ""


def folders():
    found = {}
    for d in (MINE, HOME / ".icons", Path("/usr/local/share/icons"), Path("/usr/share/icons")):
        for t in sorted(d.iterdir()) if d.is_dir() else []:
            if t.name != "default" and not t.name.startswith(".") and (t / "cursors").is_dir() and any((t / "cursors" / n).exists() for n in ("left_ptr", "default")): found.setdefault(t.name, t)
    return found


# ---- a picture of a theme: four of its cursors in a row
def image(f, want=48):
    b = f.read_bytes()
    if b[:4] != b"Xcur": raise ValueError
    size, _, n = struct.unpack_from("<3I", b, 4)
    toc = [struct.unpack_from("<3I", b, size + 12 * i) for i in range(min(n, 5000))]
    at = min((t for t in toc if t[0] == 0xFFFD0002), key=lambda t: abs(t[1] - want))[2]
    w, h = struct.unpack_from("<2I", b, at + 16)
    if w * h > 1 << 18: raise ValueError
    return w, h, b[at + 36:at + 36 + w * h * 4]


def picture(cursors, out, cell=64):
    names = (("left_ptr", "default"), ("hand2", "pointer", "pointing_hand"), ("xterm", "text"), ("move", "fleur", "all-scroll"))
    page = bytearray(cell * len(names) * cell * 4)
    for k, options in enumerate(names):
        try: w, h, px = image(next(cursors / o for o in options if (cursors / o).exists()))
        except (StopIteration, ValueError, OSError, struct.error): continue
        left, top = k * cell + max(0, (cell - w) // 2), max(0, (cell - h) // 2)
        for y in range(min(h, cell)):
            for x in range(min(w, cell)):
                b, g, r, a = px[(y * w + x) * 4:(y * w + x) * 4 + 4]
                if a: i = ((top + y) * cell * len(names) + left + x) * 4; page[i:i + 4] = bytes((min(255, r * 255 // a), min(255, g * 255 // a), min(255, b * 255 // a), a))
    wide = cell * len(names)
    chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    raw = b"".join(b"\0" + bytes(page[y * wide * 4:(y + 1) * wide * 4]) for y in range(cell))
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">2I5B", wide, cell, 8, 6, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


# ---- what is chosen
def chosen():
    try: t = DATA.read_text()
    except OSError: return "", 24
    name, size = re.search(r'theme = "([^"\\]+)"', t), re.search(r"size = (\d+)", t)
    return name[1] if name else "", int(size[1]) if size else 24


def listing():
    have = folders(); now, size = chosen(); rows = []
    for n in [*MORE, *sorted(set(have) - set(MORE), key=str.lower)]:
        pic = ASSETS / f"{n}.png"
        if not pic.exists():
            pic = CACHE / f"{n}-{int((have[n] / 'cursors').stat().st_mtime)}.png"
            if not pic.exists(): picture(have[n] / "cursors", pic)
        rows.append({"id": n, "name": re.sub(r"[-_]+", " ", n).replace(" cursors", ""), "have": n in have or (ASSETS / f"{n}.tar.xz").exists(), "picture": str(pic)})
    return {"rows": rows, "now": now, "size": size}


def fetch(name):
    """puts a theme of the list above in the home folder"""
    pack = ASSETS / f"{name}.tar.xz"
    if pack.exists(): data = pack.read_bytes()
    else:
        try:
            with urllib.request.urlopen(urllib.request.Request(f"{WEB}/{name}.tar.xz", headers={"User-Agent": "Ararya-Shell"}), timeout=30) as r: data = r.read(20_000_000)
        except OSError: raise Bad("It could not be fetched. Check the internet connection")
    if hashlib.sha256(data).hexdigest() != MORE[name]: raise Bad("The file is not the one it should be, so it was not installed")
    MINE.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=MINE, prefix=".ararya-") as room:
        with tempfile.TemporaryFile() as f:
            f.write(data); f.seek(0)
            with tarfile.open(fileobj=f, mode="r:xz") as t: t.extractall(room, filter="data")
        if not (MINE / name).exists(): os.rename(Path(room) / name, MINE / name)


def choose(name, size):
    if not 16 <= size <= 96: raise Bad("This size is not possible")
    if name not in folders():
        if name not in MORE: raise Bad("This cursor is not installed")
        fetch(name)
    d = MINE / "default"
    if d.is_symlink(): d.unlink()
    d.mkdir(parents=True, exist_ok=True)
    f = d / "index.theme"
    if f.exists() and "Ararya" not in f.read_text(errors="replace") and not (d / "index.theme.before-ararya").exists(): shutil.copy2(f, d / "index.theme.before-ararya")
    f.write_text(f"# Written by Ararya Shell\n[Icon Theme]\nName=Default\nInherits={name}\n")
    HYPR.mkdir(parents=True, exist_ok=True)
    DATA.write_text(f'-- Written by Ararya Shell: Settings > Appearance > Mouse cursor\nreturn {{ theme = "{name}", size = {size} }}\n')
    show(name, size)
    return {"done": True, "now": name, "size": size}


def show(name, size):
    run("hyprctl", "setcursor", name, str(size))
    for k, v in (("cursor-theme", name), ("cursor-size", str(size))): run("gsettings", "set", "org.gnome.desktop.interface", k, v)


def start():
    """when the shell starts: Bibata the first time, unless you chose a cursor before"""
    name, size = chosen()
    if name and name in folders(): show(name, size); return {"done": True, "now": name, "size": size}
    if not name:
        old = run("gsettings", "get", "org.gnome.desktop.interface", "cursor-theme").strip("'")
        name = old if old not in ("", "default", "Adwaita") and old in folders() else FIRST
        n = run("gsettings", "get", "org.gnome.desktop.interface", "cursor-size"); size = int(n) if n.isdigit() and 16 <= int(n) <= 96 else 24
    return choose(name if name in MORE or name in folders() else FIRST, size)


def main():
    what, *a = sys.argv[1:] or ["list"]
    try: r = {"list": listing, "set": lambda: choose(a[0], int(a[1])), "start": start}[what]()
    except (Bad, OSError, ValueError, LookupError, tarfile.TarError) as e: r = {"error": str(e) if isinstance(e, Bad) else f"That did not work: {e}"}
    print(json.dumps(r))


if __name__ == "__main__":
    main()
