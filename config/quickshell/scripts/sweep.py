#!/usr/bin/env python3
"""What fills the disk and is of no use: caches, old packages, crash reports, the Trash (JSON).
  sweep.py list             looks, changes nothing
  sweep.py remove ID...     deletes for good what list shows under these names, one line of JSON per step
  sweep.py system ID...     the ones that belong to the system, with sudo (Ararya runs it as a job)
Only what makes itself again is "safe" and part of Clean all. A folder nobody knows is shown, never picked for you.
"""
import json, os, re, shutil, subprocess, sys, time
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent)); sys.dont_write_bytecode = True
import clean

HOME, CACHE = clean.HOME, clean.HOME / ".cache"
# folder in ~/.cache: name, what it is, programs that must be closed first
KNOWN = {
    "thumbnails": ("Previews of files", "Made again when you open a folder", ()), "mozilla": ("Firefox", "Parts of websites", ("firefox", "firefox-bin")), "zen": ("Zen", "Parts of websites", ("zen", "zen-bin")),
    "librewolf": ("LibreWolf", "Parts of websites", ("librewolf",)), "chromium": ("Chromium", "Parts of websites", ("chromium",)), "google-chrome": ("Chrome", "Parts of websites", ("chrome", "google-chrome-stable")),
    "BraveSoftware": ("Brave", "Parts of websites", ("brave",)), "vivaldi": ("Vivaldi", "Parts of websites", ("vivaldi-bin",)), "net.imput.helium": ("Helium", "Parts of websites", ("helium",)), "thunderbird": ("Thunderbird", "Parts of mails", ("thunderbird",)),
    "yay": ("yay", "Built packages and their sources", ("yay", "makepkg")), "paru": ("paru", "Built packages and their sources", ("paru", "makepkg")), "winetricks": ("Winetricks", "Downloads", ("winetricks",)), "protonfixes": ("Proton fixes", "Downloads", ()),
    "mesa_shader_cache": ("Graphics", "Shaders, made again while you play", ()), "mesa_shader_cache_db": ("Graphics", "Shaders, made again while you play", ()), "nvidia": ("NVIDIA", "Shaders, made again while you play", ()), "radv_builtin_shaders": ("Graphics", "Shaders", ()),
    "composer": ("Composer", "Downloads", ("composer",)), "Homebrew": ("Homebrew", "Downloads", ("brew",)), "electron": ("Electron", "Downloads", ()), "electron-builder": ("Electron Builder", "Downloads", ()), "node-gyp": ("node-gyp", "Downloads", ()),
    "typescript": ("TypeScript", "Downloads", ()), "deno": ("Deno", "Downloads", ("deno",)), "go-build": None, "yarn": None, "pip": None, "uv": None,
}
OWN = ("quickshell", "ararya", "fontconfig", "matugen", "awww", "swww", "cliphist")          # small, and in use by the desktop
WEB = ("Cache", "Code Cache", "GPUCache", "DawnCache", "DawnGraphiteCache", "DawnWebGPUCache", "ShaderCache", "GrShaderCache")
DUMPS, LOGS, PACKS = (Path(os.environ.get("SWEEP_ROOT", "/") + p) for p in ("var/lib/systemd/coredump", "var/log/journal", "var/cache/pacman/pkg"))
FORTNIGHT = 14 * 86400


def real(p): return p.is_dir() and not p.is_symlink() and p.resolve() == p and p.stat().st_uid == os.getuid()
def short(p): return "~/" + str(p.relative_to(HOME))
def out(*a): return subprocess.run(a, capture_output=True, text=True, timeout=40, env=os.environ | {"LC_ALL": "C"}).stdout


def opened():
    """Files that programs of this user have open right now, and whose they are."""
    seen = []
    for d in Path("/proc").iterdir():
        if not d.name.isdigit(): continue
        try:
            who = (d / "comm").read_text().strip()
            for n in ["cwd", "exe", *("fd/" + f for f in os.listdir(d / "fd"))]:
                try: at = os.readlink(d / n)
                except OSError: continue
                if at.startswith(str(HOME)): seen.append((at, who))
        except OSError: pass
    return seen


def holder(p, files):
    s = str(p); return next((w for at, w in files if at == s or at.startswith(s + "/")), "")


def look():
    """Everything there is to clean, with the folders each one empties."""
    procs, files, items = clean.running(), opened(), []
    names = {k for args, exe, _, comm in procs for k in (comm.split(":")[0], os.path.basename(exe), os.path.basename(args[0]) if args else "")}
    def put(id, name, what, paths, safe=True, tools=(), icon="cached", near=None, big=1_000_000):
        paths = [p for p in paths if real(p)]
        sizes = [clean.measure(p) for p in paths]
        if not paths or None in sizes or sum(sizes) < big: return
        used = next((t for t in tools if t in names), "") or next((h for h in (holder(p, files) for p in near or paths) if h), "")
        items.append({"id": id, "name": name, "what": what, "short": short(paths[0]) if len(paths) == 1 else short(paths[0].parent), "path": str(paths[0]), "size": sum(sizes), "safe": safe, "used": used, "icon": icon, "root": False, "paths": paths})
    try: kids = sorted(e for e in CACHE.iterdir()) if real(CACHE) else []
    except OSError: kids = []
    for k in kids:
        if k.name in OWN: continue
        if k.name not in KNOWN: put("cache:" + k.name, k.name, "Not known here. Look inside before you delete it", [k], safe=False, icon="folder", big=20_000_000)
        elif KNOWN[k.name]: n, w, t = KNOWN[k.name]; put("cache:" + k.name, n, w, [k], tools=t, icon="image" if k.name == "thumbnails" else "language" if "website" in w else "cached")
    for f, name, tools in clean.CACHES: put("dev:" + f, name, "Downloads for developers, fetched again when needed", [HOME / f], tools=tools, icon="code")
    # programs made with web technology keep a browser cache of their own
    try: apps = sorted((HOME / ".config").iterdir())
    except OSError: apps = []
    for a in apps:
        if real(a) and (a / "Cache/Cache_Data").is_dir(): put("app:" + a.name, a.name, "Cache of the app", [a / w for w in WEB], icon="web_asset", near=[a])
    trash = HOME / ".local/share/Trash"
    if real(trash) and any((trash / "files").glob("*")): put("trash", "Trash", f"{len(list((trash / 'files').iterdir()))} things you threw away", [trash], safe=False, icon="delete", big=1)
    steam = HOME / ".local/share/Steam/steamapps/shadercache"
    put("steam", "Steam shaders", "Fetched and made again: games start slower the first time", [steam], safe=False, tools=("steam", "steamwebhelper"), icon="stadia_controller")
    # the system's own, for which it needs your password
    def sys_(id, name, what, size, safe=True, icon="inventory_2", at="", more=1_000_000):
        if size >= more: items.append({"id": id, "name": name, "what": what, "short": at, "path": at, "size": size, "safe": safe, "used": "", "icon": icon, "root": True, "paths": []})
    if shutil.which("paccache"):
        gone = {}
        for a in (("-dvk1",), ("-dvuk0",)):
            for l in out("paccache", *a, "-c", str(PACKS)).splitlines():
                p = PACKS / l.rsplit("/", 1)[-1].strip()
                if ".pkg.tar" in l and p.is_file(): gone[p] = p.stat().st_size
        sys_("packages", "Old packages", "Earlier versions, and packages you removed. The current ones stay", sum(gone.values()), at=str(PACKS))
    def files_in(d, old=0):
        n = 0
        for at, _, fs in os.walk(d):
            for f in fs:
                try: s = os.lstat(os.path.join(at, f))
                except OSError: continue
                if time.time() - s.st_mtime > old and (not old or "@" in f): n += s.st_blocks * 512
        return n
    sys_("crashes", "Crash reports", "Memory of programs that crashed", files_in(DUMPS), icon="bug_report", at=str(DUMPS))
    sys_("logs", "Old logs", "Older than two weeks", files_in(LOGS, FORTNIGHT), icon="article", at=str(LOGS))
    if shutil.which("pacman"):
        lone = out("pacman", "-Qtdq").split()
        if lone:
            size = sum(float(n) * {"B": 1, "KiB": 1024, "MiB": 1024 ** 2, "GiB": 1024 ** 3}.get(u, 0) for n, u in re.findall(r"Installed Size\s*: ([\d.]+) (\w+)", out("pacman", "-Qi", *lone)))
            sys_("unused", "Packages nothing needs", ", ".join(lone[:8]) + (f" and {len(lone) - 8} more" if len(lone) > 8 else ""), int(size), safe=False, icon="extension_off", more=1)
    return sorted(items, key=lambda i: (not i["safe"], -i["size"]))


def say(**m): print(json.dumps(m), flush=True)


def remove(ids):
    freed, bad = 0, []
    for i in (i for i in look() if i["id"] in ids and not i["root"]):
        if i["used"]: bad.append(f"{i['name']} is in use by {i['used']}"); continue
        say(now=i["name"])
        for p in i["paths"]:
            before = clean.measure(p) or 0
            for k in list(p.iterdir()):          # the folder itself stays, some programs expect it
                try:
                    if k.is_dir() and not k.is_symlink(): clean.wipe(k)
                    else: k.unlink()
                except FileNotFoundError: pass
                except OSError as e: bad.append(f"{i['name']}: {e.strerror}"); break
            freed += max(0, before - (clean.measure(p) or 0))
    say(done=True, freed=freed, error=". ".join(bad))


def system(ids):
    for i in ids:
        cmds = {"packages": [["paccache", "-rvk1"], ["paccache", "-rvuk0"]], "crashes": [["find", str(DUMPS), "-xdev", "-type", "f", "-delete"]],
            "logs": [["journalctl", "--rotate"], ["journalctl", "--vacuum-time=2weeks"]], "unused": [["pacman", "-Rs", *out("pacman", "-Qtdq").split()]]}.get(i)
        if not cmds or cmds[0][-1] == "-Rs": continue
        for c in cmds:
            r = subprocess.run(["sudo", *c]).returncode
            if r: sys.exit(r)


if __name__ == "__main__":
    if sys.argv[1:] == ["list"]:
        d = shutil.disk_usage(HOME); print(json.dumps({"free": d.free, "total": d.total, "items": [{k: v for k, v in i.items() if k != "paths"} for i in look()]}))
    elif sys.argv[1:2] == ["remove"] and len(sys.argv) > 2: remove(sys.argv[2:])
    elif sys.argv[1:2] == ["system"] and len(sys.argv) > 2: system(sys.argv[2:])
    else: sys.exit(__doc__)
