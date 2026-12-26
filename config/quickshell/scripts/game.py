#!/usr/bin/env python3
"""Games for Ararya Game: state | save JSON [restart] | look ID on|off | play ID | add FILE [NAME] | forget ID [all] | stop ID | set ID JSON | run ID | folder PATH | unfolder PATH | catalog [fresh] | get SOURCE TAG | drop NAME | perf | mangohud JSON | gamemode JSON

Steam keeps its settings in memory and writes them when it closes, so they are only changed while it is closed.
Ids: a number is Steam, own:x a Windows program you added (run by umu), ps:x a PlayStation game (run by its emulator), heroic:store:x and lutris:x come from those apps.
"""
import concurrent.futures, contextlib, fcntl, hashlib, json, os, re, shlex, shutil, signal, sqlite3, struct, subprocess, sys, tempfile, time, urllib.error, urllib.parse, urllib.request
from pathlib import Path

HOME = Path.home()
CONF = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
CACHE = Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache") / "ararya/game"
STEAM = next((p for p in (HOME / ".local/share/Steam", HOME / ".steam/steam") if (p / "config").is_dir()), HOME / ".local/share/Steam")
TOOLS = STEAM / "compatibilitytools.d"
GH = os.environ.get("ARARYA_GAME_GITHUB", "https://api.github.com")
DAWN = os.environ.get("ARARYA_GAME_DAWN", "https://dawn.wine/api/v1")
SOURCES = {
    "ge": {"name": "Proton-GE", "note": "The usual choice. Videos and fixes that Valve's Proton lacks.", "url": f"{GH}/repos/GloriousEggroll/proton-ge-custom/releases?per_page=12"},
    "dw": {"name": "DW-Proton", "note": "For anime and gacha games such as Wuthering Waves.", "url": f"{DAWN}/repos/dawn-winery/dwproton/releases?limit=12"},
    "cachyos": {"name": "Proton-CachyOS", "note": "Tuned for speed, with newer parts.", "url": f"{GH}/repos/CachyOS/proton-cachyos/releases?per_page=30"},
}
ADVICE = {"3513350": "dw"}         # games known to need a certain build
NOT_GAMES = re.compile(r"^(Proton\b|Steam Linux Runtime|Steamworks Common)")
BIG = 3_000_000_000


class Bad(Exception):
    pass


def run(*a, **k):
    return subprocess.run(a, capture_output=True, text=True, stdin=subprocess.DEVNULL, **k)


def say(**k):
    print(json.dumps(k), flush=True)


def write(path, text):
    """all or nothing, and with the rights the file had"""
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, new = tempfile.mkstemp(dir=path.parent, prefix="." + path.name)
    try:
        with os.fdopen(fd, "w", encoding="utf-8", errors="surrogateescape", newline="") as f: f.write(text)
        os.chmod(new, path.stat().st_mode & 0o777 if path.exists() else 0o644)
        os.replace(new, path)
    except BaseException:
        with contextlib.suppress(OSError): os.unlink(new)
        raise


def read(path):
    try: return path.read_bytes().decode("utf-8", "surrogateescape")
    except OSError: return ""


# ---- Steam's text files: lists of [key, text or list], so order and doubles stay
def parse(text):
    root = []; stack = [root]; key = None
    for m in re.finditer(r'"((?:[^"\\]|\\.)*)"|([{}])|//[^\n]*|([^\s{}"]+)', text, re.S):
        if m[2] == "{":
            if key is None: raise Bad("This Steam file looks damaged")
            new = []; stack[-1].append([key, new]); stack.append(new); key = None
        elif m[2] == "}":
            if len(stack) == 1 or key is not None: raise Bad("This Steam file looks damaged")
            stack.pop()
        elif m[1] is not None or m[3]:
            word = m[1] if m[1] is not None else m[3]       # as it is written, so what is not touched stays the same
            if key is None: key = word
            else: stack[-1].append([key, word]); key = None
    if len(stack) != 1 or key is not None: raise Bad("This Steam file looks damaged")
    return root


def dump(tree, deep=0):
    tab = "\t" * deep
    q = lambda s: f'"{s}"'
    return "".join(f"{tab}{q(k)}\n{tab}{{\n{dump(v, deep + 1)}{tab}}}\n" if isinstance(v, list) else f"{tab}{q(k)}\t\t{q(v)}\n" for k, v in tree)


def dig(tree, *path, make=False):
    for name in path:
        hit = next((v for k, v in tree if k.lower() == name.lower() and isinstance(v, list)), None)
        if hit is None:
            if not make: return []
            hit = []; tree.append([name, hit])
        tree = hit
    return tree


def value(tree, name, other=""):
    v = next((v for k, v in tree if k.lower() == name.lower() and isinstance(v, str)), other)
    return re.sub(r"\\(.)", lambda x: {"n": "\n", "t": "\t"}.get(x[1], x[1]), v, flags=re.S)


def put(tree, name, v):
    v = v.replace("\\", "\\\\").replace('"', '\\"').replace("\t", "\\t")
    for row in tree:
        if row[0].lower() == name.lower(): row[1] = v; return
    tree.append([name, v])


def cut(tree, name):
    tree[:] = [r for r in tree if r[0].lower() != name.lower()]


# ---- what runs
def processes():
    for d in Path("/proc").iterdir():
        if d.name.isdigit():
            with contextlib.suppress(OSError):
                if d.stat().st_uid == os.getuid(): yield d


def env(d):
    with contextlib.suppress(OSError):
        return dict(x.split("=", 1) for x in (d / "environ").read_bytes().decode("utf-8", "replace").split("\0") if "=" in x)
    return {}


def busy():
    """(Steam is open, games that run, Windows folders in use), only for this home"""
    steam, games, folders = False, set(), set()
    for d in processes():
        with contextlib.suppress(OSError):
            name = (d / "comm").read_text().strip()
            if name == "steam" and env(d).get("HOME") == str(HOME): steam = True
            elif name == "wineserver" and (p := env(d).get("WINEPREFIX")): folders.add(os.path.realpath(p))
            elif name == "reaper" and env(d).get("HOME") == str(HOME) and (m := re.search(r"\0AppId=(\d+)\0", (d / "cmdline").read_text(errors="replace"))): games.add(m[1])
    return steam, games, folders


# ---- games and compatibility tools
def libraries():
    out = [STEAM]
    with contextlib.suppress(Bad):
        for _, v in dig(parse(read(STEAM / "steamapps/libraryfolders.vdf")), "libraryfolders"):
            if isinstance(v, list) and (p := Path(value(v, "path"))).is_dir() and not any(p.samefile(o) for o in out if o.exists()): out.append(p)
    return out


def local():
    """settings of the account used last"""
    ids = []
    with contextlib.suppress(Bad):
        users = [(value(v, "MostRecent", value(v, "AutoLogin")) == "1", int(value(v, "Timestamp", "0") or 0), int(k) - 76561197960265728) for k, v in dig(parse(read(STEAM / "config/loginusers.vdf")), "users") if k.isdigit()]
        ids = [str(u[2]) for u in sorted(users, reverse=True)]
    for i in ids:
        if (f := STEAM / "userdata" / i / "config/localconfig.vdf").exists(): return f
    found = sorted(STEAM.glob("userdata/[1-9]*/config/localconfig.vdf"), key=lambda f: f.stat().st_mtime, reverse=True)
    return found[0] if found else None


def art(app):
    d = STEAM / "appcache/librarycache"
    def find(*names):
        for n in names:
            for f in (*d.glob(f"{app}/{n}"), *d.glob(f"{app}/*/{n}"), *d.glob(f"{app}_{n}")): return str(f)
        return ""
    return {"cover": find("library_600x900.jpg", "library_capsule.jpg"), "hero": find("library_hero.jpg", "library_header.jpg", "header.jpg")}


def official(folder):
    """what Steam calls its own builds"""
    if m := re.match(r"Proton (\d+)\.(\d+)", folder): return "proton_" + (m[1] if int(m[1]) >= 7 else m[1] + m[2])
    return {"Proton - Experimental": "proton_experimental", "Proton Hotfix": "proton_hotfix"}.get(folder, "")


def weight(p):
    n = 0
    for at, _, files in os.walk(p):
        for f in files:
            with contextlib.suppress(OSError): n += os.lstat(os.path.join(at, f)).st_size
    return n


def installed(sizes=False):
    out = []
    for lib in libraries():
        for d in sorted((lib / "steamapps/common").glob("Proton*")):
            if (n := official(d.name)) and (d / "proton").exists(): out.append({"name": n, "title": d.name.replace(" - ", " "), "own": False, "path": str(d), "size": 0})
    for d in sorted(TOOLS.glob("*"), reverse=True) if TOOLS.is_dir() else []:
        if d.name.startswith(".") or not (d / "compatibilitytool.vdf").exists(): continue
        with contextlib.suppress(Bad):
            for k, v in dig(parse(read(d / "compatibilitytool.vdf")), "compatibilitytools", "compat_tools"):
                if not isinstance(v, list): continue
                try: mark = json.loads(read(d / ".ararya") or "{}")
                except ValueError: mark = {}
                out.append({"name": k, "title": value(v, "display_name", k), "own": True, "path": str(d), "size": weight(d) if sizes else 0, "source": mark.get("source", ""), "tag": mark.get("tag", "")})
    return out


def scale():
    try:
        m = json.loads(run("hyprctl", "monitors", "-j", timeout=4).stdout)
        return float(next((x for x in m if x.get("focused")), m[0])["scale"])
    except (OSError, ValueError, LookupError, TypeError, subprocess.SubprocessError): return 1.0


def steam_games(playing, dpi):
    if not (STEAM / "config").is_dir(): return {}, "", False
    main = parse(read(STEAM / "config/config.vdf"))
    picked = {k: value(v, "name") for k, v in dig(main, "InstallConfigStore", "Software", "Valve", "Steam", "CompatToolMapping") if isinstance(v, list)}
    f = local()
    apps = {k: v for k, v in dig(parse(read(f)), "UserLocalConfigStore", "Software", "Valve", "Steam", "apps") if isinstance(v, list)} if f else {}
    games = {}
    for lib in libraries():
        for m in (lib / "steamapps").glob("appmanifest_*.acf"):
            with contextlib.suppress(Bad):
                a = dig(parse(read(m)), "AppState"); app, name = value(a, "appid"), value(a, "name")
                if not app.isdigit() or NOT_GAMES.search(name): continue
                prefix = lib / "steamapps/compatdata" / app / "pfx"
                mine = apps.get(app, [])
                games[app] = {"id": app, "from": "Steam", "name": name, "size": int(value(a, "SizeOnDisk", "0") or 0), "tool": picked.get(app, ""), "options": value(mine, "LaunchOptions"), "played": int(value(mine, "LastPlayed", "0") or 0), "minutes": int(value(mine, "Playtime", "0") or 0),
                              "running": app in playing, "prefix": str(prefix) if prefix.is_dir() else "", "folder": str(lib / "steamapps/common" / value(a, "installdir")), "look": looks(prefix, dpi), "advice": ADVICE.get(app, ""), **art(app)}
    return games, picked.get("0", ""), bool(f)


def blank(**k):
    return {"size": 0, "tool": "", "options": "", "played": 0, "minutes": 0, "running": False, "prefix": "", "folder": "", "look": False, "advice": "", "cover": "", "hero": "", **k}


# ---- Windows programs you added yourself
OWN = CONF / "ararya/games.json"


def table(f):
    """a list of ours. One that got damaged is put aside, so the next change does not write over it"""
    try:
        t = json.loads(read(f) or "{}")
        if isinstance(t, dict): return t
    except ValueError: pass
    with contextlib.suppress(OSError): os.replace(f, f.with_name(f.name + ".damaged"))
    return {}


@contextlib.contextmanager
def alone(f):
    """two at once, such as a game that ends while you add another, wait for each other"""
    f.parent.mkdir(parents=True, exist_ok=True)
    with open(f.with_name("." + f.name + ".lock"), "w") as l: fcntl.flock(l, fcntl.LOCK_EX); yield


def book(): return {k: g for k, g in table(OWN).items() if isinstance(g, dict) and {"name", "exe", "prefix"} <= set(g)}


def keep_book(b): write(OWN, json.dumps(b, indent=1, ensure_ascii=False))


@contextlib.contextmanager
def edit():
    with alone(OWN): b = book(); yield b; keep_book(b)


def inside(folder, folders):
    return any(os.path.realpath(p) in folders for p in (folder, folder / "pfx"))


def own_games(folders, dpi):
    out = {}
    for k, g in book().items():
        p = Path(g["prefix"])
        out["own:" + k] = blank(id="own:" + k, name=g["name"], tool=g.get("tool", ""), options=g.get("options", ""), played=g.get("played", 0), minutes=g.get("seconds", 0) // 60, running=inside(p, folders),
                                prefix=str(p) if (p / "drive_c").is_dir() else "", cover=g.get("cover", "") if os.path.isfile(g.get("cover", "")) else "", folder=str(Path(g["exe"]).parent), look=g.get("look", True), missing=not Path(g["exe"]).exists(), **{"from": "Added by you"})
    return out


def add(exe, name=""):
    f = Path(urllib.parse.unquote(exe[7:]) if exe.startswith("file://") else exe).expanduser()
    if not f.is_absolute() or not f.is_file() or f.suffix.lower() not in (".exe", ".msi", ".bat"): raise Bad("Choose a Windows program, a file that ends in .exe or .msi")
    if any(g["exe"] == str(f) for g in book().values()): raise Bad("This one is already here")
    dull = re.compile(r"(?i)^(bin(aries)?|win(32|64|dows)?|x64|x86|release|game|downloads?|desktop)$")
    name = name.strip() or (f.stem if re.search(r"(?i)setup|install", f.stem) else next((p.name for p in f.parents if p.name and not dull.match(p.name) and p != HOME and HOME in p.parents), f.stem))
    stem = re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")[:60] or "game"; k = stem; n = 2
    best = next((t["name"] for t in installed() if t["own"]), "")
    with edit() as b:
        while k in b or (HOME / "Games/Ararya" / k).exists(): k = f"{stem}-{n}"; n += 1
        b[k] = {"name": name[:80], "exe": str(f), "prefix": str(HOME / "Games/Ararya" / k), "tool": best, "options": "", "look": True}
    return {"done": True, "id": "own:" + k}


def forget(app, all_=False):
    """out of the list. With all_, its Windows goes to the trash, never the folder of the game"""
    g = book().get(app[4:]) if app[:4] == "own:" else None
    if not g: raise Bad("Unknown game")
    p = Path(g["prefix"])
    if inside(p, busy()[2]): raise Bad("The game is running. Close it first.")
    if all_ and p.is_dir():
        if p.is_symlink() or p.parent != HOME / "Games/Ararya" or p in Path(g["exe"]).parents: raise Bad("The game itself is in there. Move it out first, or delete that folder yourself")
        if run("gio", "trash", str(p)).returncode: raise Bad("It could not be moved to the trash")
    with edit() as b: b.pop(app[4:], None)
    return {"done": True}


def change(app, new):
    """name and picture of a game you added"""
    if app[:4] != "own:": raise Bad("Unknown game")
    with edit() as b:
        if app[4:] not in b: raise Bad("Unknown game")
        for k, v in new.items():
            v = " ".join(str(v).split()) if k == "name" else str(v)
            if k == "name" and v: b[app[4:]]["name"] = v[:80]
            elif k == "cover" and (not v or Path(v).is_absolute() and Path(v).is_file() and Path(v).suffix.lower() in (".png", ".jpg", ".jpeg", ".webp")): b[app[4:]]["cover"] = v
            else: raise Bad("That picture can not be used" if k == "cover" else "That cannot be set")
    return {"done": True}


def family(pid, tree):
    out = [pid]
    for x in tree.get(pid, []): out += family(x, tree)
    return out


def stop(app):
    """ends a game that hangs: first asked, then by force. Only what belongs to this one game"""
    def mine():
        tree, roots, out = {}, set(), set(); homes = set()
        if app[:4] == "own:" and (g := book().get(app[4:])): homes = {os.path.realpath(p) for p in (g["prefix"], g["prefix"] + "/pfx")}
        elif app[:7] == "heroic:" and (g := heroic_games(set(), 96).get(app)) and g["prefix"]: homes = {os.path.realpath(g["prefix"]), os.path.realpath(os.path.dirname(g["prefix"]) if g["prefix"].endswith("/pfx") else g["prefix"])}
        for d in processes():
            with contextlib.suppress(OSError, ValueError, IndexError):
                pid = int(d.name); tree.setdefault(int((d / "stat").read_text().rsplit(")", 1)[1].split()[1]), []).append(pid)
                line = (d / "cmdline").read_text(errors="replace")
                if app.isdigit() and (d / "comm").read_text().strip() == "reaper" and f"\0AppId={app}\0" in line: roots.add(pid)
                elif not app.isdigit() and f"game.py\0run\0{app}\0" in line: roots |= {pid}
                elif homes and (p := env(d).get("WINEPREFIX")) and os.path.realpath(p) in homes: out.add(pid)
        for r in roots: out |= set(family(r, tree))
        # the one that counts the time and Steam's own watcher end by themselves when the game is gone
        return out - roots - {os.getpid(), os.getppid()}
    if not (app.isdigit() or re.fullmatch(r"(own|ps|heroic):[\w:.-]+", app)): raise Bad("This one can only be closed in its own app")
    found = mine()
    if not found: raise Bad("It is not running any more")
    for sig, wait in ((signal.SIGTERM, 5), (signal.SIGKILL, 2)):
        for p in mine():
            with contextlib.suppress(OSError): os.kill(p, sig)
        end = time.time() + wait
        while time.time() < end and mine(): time.sleep(.2)
        if not mine(): break
    if mine(): raise Bad("It does not let itself be closed. Log out and in again")
    return {"done": True}


def note(title, words):
    with contextlib.suppress(OSError, subprocess.SubprocessError): run("notify-send", "-a", "Ararya Game", title, words.replace("<", " ").replace("&", " "), timeout=5)


def split_options(text):
    """what Steam does with launch options: words before %command% go in front, NAME=value is set, the rest goes to the game"""
    front, _, back = text.partition("%command%") if "%command%" in text else ("", "", text)
    env_, lead = {}, []
    for w in shlex.split(front):
        if not lead and (m := re.fullmatch(r"([A-Za-z_]\w*)=(.*)", w, re.S)): env_[m[1]] = m[2]
        else: lead.append(w)
    return env_, lead, shlex.split(back)


def run_own(app):
    """starts it and stays until it ends, so the time can be counted"""
    g = book().get(app[4:]) if app[:4] == "own:" else None
    if not g: raise Bad("Unknown game")
    if not shutil.which("umu-run"): raise Bad("umu-launcher is missing, see Tools")
    tool = next((t["path"] for t in installed() if t["name"] == g.get("tool")), "")
    if g.get("tool") and not tool: note(g["name"], f"{g['tool']} is gone, so it starts with the newest one there is")
    if not Path(g["exe"]).is_file(): raise Bad("The program is gone. Was it moved?")
    prefix = Path(g["prefix"]); prefix.mkdir(parents=True, exist_ok=True)
    if shutil.disk_usage(prefix).free < 2_000_000_000 and not (prefix / "user.reg").exists(): note(g["name"], "The disk is almost full. Its Windows needs about 1 GB"); raise Bad("The disk is almost full")
    more, lead, args = split_options(g.get("options", ""))
    e = {**os.environ, "WINEPREFIX": str(prefix), "GAMEID": "umu-default", **({"PROTONPATH": tool} if tool else {}), **more}
    if not (prefix / "user.reg").exists(): subprocess.run(["umu-run", ""], env=e, timeout=900)
    with contextlib.suppress(Bad): dress(prefix / "user.reg", g.get("look", True), round(scale() * 96))
    exe = ["msiexec", "/i", g["exe"]] if g["exe"].lower().endswith(".msi") else [g["exe"]]
    began = time.time(); code = 0
    try: code = subprocess.run([*lead, "umu-run", *exe, *args], env=e, cwd=Path(g["exe"]).parent).returncode
    except FileNotFoundError as x: note(g["name"], f"{x.filename} is not installed. Take it out of the launch options, or install it under Tools"); raise Bad(f"{x.filename} is not installed")
    finally:
        with edit() as b:
            if app[4:] in b: b[app[4:]].update(played=int(time.time()), seconds=b[app[4:]].get("seconds", 0) + int(time.time() - began))
    if code > 0 and time.time() - began < 20: note(g["name"], "It closed right away. Try another Proton for it in Ararya Game, or take out its launch options")
    return {"done": True}


# ---- Epic, GOG and Amazon, through Heroic
HEROIC = CONF / "heroic"
SHOPS = {"legendary": "Epic", "gog": "GOG", "nile": "Amazon", "sideload": "Heroic"}


def heroic_settings(app):
    f = HEROIC / "GamesConfig" / f"{app}.json"
    try: t = json.loads(read(f) or "{}")
    except ValueError: t = {}
    return f, t, t.get(app) if isinstance(t.get(app), dict) else {}


def heroic_games(folders, dpi):
    out = {}
    for store, f in (("legendary", "store_cache/legendary_library.json"), ("gog", "store_cache/gog_library.json"), ("nile", "store_cache/nile_library.json"), ("sideload", "sideload_apps/library.json")):
        try: t = json.loads(read(HEROIC / f) or "{}")
        except ValueError: continue
        for g in t.get("library") or t.get("games") or []:
            app = str(g.get("app_name", ""))
            if not g.get("is_installed") or not re.fullmatch(r"[\w.-]+", app): continue
            s = heroic_settings(app)[2]; p = Path(s.get("winePrefix") or "/nowhere"); p = p / "pfx" if (p / "pfx").is_dir() else p
            pic = lambda k: next((str(x) for u in (g.get(k),) if u for x in (HEROIC / "images-cache").glob(hashlib.sha256(u.encode()).hexdigest() + "*") if x.suffix != ".err"), "")
            i = f"heroic:{store}:{app}"
            out[i] = blank(id=i, name=str(g.get("title") or app), tool=os.path.basename(os.path.dirname(s.get("wineVersion", {}).get("bin", ""))), running=inside(p, folders), prefix=str(p) if (p / "drive_c").is_dir() else "",
                           folder=str((g.get("install") or {}).get("install_path") or g.get("folder_name") or ""), look=looks(p, dpi), cover=pic("art_square"), hero=pic("art_cover"), **{"from": SHOPS[store]})
    return out


def heroic_save(app, tool):
    if any((d / "comm").exists() and read(d / "comm").strip() == "heroic" for d in processes()): raise Bad("Close Heroic first, or it forgets this")
    f, t, s = heroic_settings(app)
    if tool: s["wineVersion"] = {"bin": tool["path"] + "/proton", "name": "Proton - " + os.path.basename(tool["path"]), "type": "proton"}
    else: s.pop("wineVersion", None)
    t[app] = s; t.setdefault("version", "v0"); t.setdefault("explicit", True)
    write(f, json.dumps(t, indent=2))


def lutris_games():
    out = {}; d = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share") / "lutris"
    if not (d / "pga.db").exists(): return out
    with contextlib.suppress(sqlite3.Error):
        db = sqlite3.connect(f"file:{urllib.parse.quote(str(d / 'pga.db'))}?mode=ro", uri=True, timeout=1)
        for i, slug, name, runner, folder, last, hours in db.execute("SELECT id, slug, name, runner, directory, lastplayed, playtime FROM games WHERE installed = 1"):
            if runner == "steam": continue          # already here
            cover = next((str(f) for at in (d / "coverart", Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache") / "lutris/coverart") for f in (at / f"{slug}.jpg", at / f"{slug}.png") if f.exists()), "")
            out[f"lutris:{i}"] = blank(id=f"lutris:{i}", name=name or slug or "Game", folder=folder or "", played=int(last or 0), minutes=int(float(hours or 0) * 60), cover=cover, **{"from": "Lutris"})
        db.close()
    return out


# ---- PlayStation, through emulators. The games and the BIOS are yours; nothing of that is downloaded
DATA = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share")
SONY = CONF / "ararya/playstation.json"
RPCS3 = CONF / "rpcs3"
CONSOLES = {
    "ps1": {"name": "PlayStation", "emulator": "DuckStation", "bin": ("duckstation-qt", "duckstation"), "aur": "duckstation-qt-bin", "bios": DATA / "duckstation/bios", "args": lambda g: ["-batch", "-fullscreen", "--", g["path"]]},
    "ps2": {"name": "PlayStation 2", "emulator": "PCSX2", "bin": ("pcsx2-qt", "pcsx2"), "aur": "pcsx2-latest-bin", "bios": CONF / "PCSX2/bios", "args": lambda g: ["-batch", "-fullscreen", "--", g["path"]]},
    "ps3": {"name": "PlayStation 3", "emulator": "RPCS3", "bin": ("rpcs3",), "aur": "rpcs3-bin", "firm": RPCS3 / "dev_flash/vsh", "args": lambda g: ["--no-gui", "--fullscreen", "%RPCS3_GAMEID%:" + g["title_id"] if g.get("title_id") else g["path"]]},
    "ps4": {"name": "PlayStation 4", "emulator": "shadPS4", "bin": ("shadps4",), "aur": "shadps4-bin", "args": lambda g: ["--fullscreen", "true", "-g", g["path"] + "/eboot.bin"]},
    "psp": {"name": "PSP", "emulator": "PPSSPP", "bin": ("PPSSPPSDL", "ppsspp"), "repo": "ppsspp", "args": lambda g: ["--fullscreen", "--escape-exit", g["path"]]},
    "vita": {"name": "PS Vita", "emulator": "Vita3K", "bin": ("vita3k", "Vita3K"), "aur": "vita3k-bin", "args": lambda g: ["--fullscreen", "-r", g["title_id"]]},
}
WORDS = {"ps1": "ps1", "psx": "ps1", "playstation": "ps1", "playstation1": "ps1", "ps2": "ps2", "playstation2": "ps2", "ps3": "ps3", "playstation3": "ps3", "ps4": "ps4", "playstation4": "ps4", "psp": "psp"}
DISCS = {".iso", ".chd", ".cue", ".bin", ".img", ".cso", ".pbp", ".m3u", ".ecm", ".zso"}


def sony():
    t = table(SONY)
    return {"folders": t.get("folders", []), "played": t.get("played", {})}


def sfo(f):
    """the little table with name and number that every game since the PSP carries"""
    try: b = f.read_bytes()[:200_000]
    except OSError: return {}
    out = {}
    with contextlib.suppress(struct.error, ValueError):
        magic, _, keys, data, n = struct.unpack_from("<4s4I", b)
        if magic != b"\0PSF": return {}
        for i in range(min(n, 200)):
            k, kind, size, _, at = struct.unpack_from("<HHIII", b, 20 + i * 16)
            if kind == 0x204: out[b[keys + k:b.index(b"\0", keys + k)].decode()] = b[data + at:data + at + size].split(b"\0")[0].decode(errors="replace").replace("\n", " ").strip()
    return out


def which_disc(f):
    """the console a disc image is for, from what is in it; "" when it is something else"""
    kind = f.suffix.lower(); hint = next((WORDS[p] for p in (re.sub(r"[^a-z0-9]", "", x.name.lower()) for x in f.parents) if p in WORDS), "")
    try:
        with open(f, "rb") as d:
            head = d.read(64)
            if kind == ".pbp": d.seek(int.from_bytes(head[36:40], "little")); return "ps1" if d.read(8) in (b"PSISOIMG", b"PSTITLEI") else "psp"
            if kind == ".cso": return hint or "psp"
            if kind == ".zso": return hint or "ps2"
            if kind == ".chd": return hint or ("" if head[:8] != b"MComprHD" else "ps2" if int.from_bytes(head[32:40], "big") > 950_000_000 else "ps1")
            if kind in (".cue", ".m3u", ".ecm"): return hint or "ps1"
            for size, skip in ((2048, 0), (2352, 24), (2352, 16)):       # plain, or with the extra bytes of a CD
                def sector(n, k=1):
                    out = b""
                    for i in range(k): d.seek((n + i) * size + skip); out += d.read(2048)
                    return out
                v = sector(16)
                if v[1:6] != b"CD001": continue
                if sector(1)[:12] == b"PlayStation3": return "ps3"
                if v[8:16] == b"PSP GAME": return "psp"
                if v[8:19] != b"PLAYSTATION": return ""
                root = sector(int.from_bytes(v[158:162], "little"), min(16, -(-int.from_bytes(v[166:170], "little") // 2048)))
                i = root.find(b"SYSTEM.CNF")
                return "ps2" if i > 33 and b"BOOT2" in sector(int.from_bytes(root[i - 31:i - 27], "little")) else "ps1"
    except OSError: pass
    return ""


def tidy(name):
    return re.sub(r"\s+", " ", re.sub(r"[(\[][^)\]]*[)\]]", "", name).replace("_", " ")).strip(" -.") or name


def find_sony():
    out = {}
    def put(kind, path, name, **k):
        i = f"ps:{kind}:" + hashlib.sha256(str(k.get("title_id") or path).encode()).hexdigest()[:12]
        out.setdefault(i, {"kind": kind, "path": str(path), "name": name, **k})
    seen = 0
    for top in dict.fromkeys([str(HOME / "Games/PlayStation"), *sony()["folders"]]):
        for at, dirs, files in os.walk(top):
            at = Path(at); seen += len(files)
            if seen > 20_000 or len(at.relative_to(top).parts) >= 5: dirs[:] = []
            if (at / "PS3_GAME/PARAM.SFO").exists():
                t = sfo(at / "PS3_GAME/PARAM.SFO"); put("ps3", at, t.get("TITLE") or tidy(at.name), icon=str(at / "PS3_GAME/ICON0.PNG")); dirs[:] = []; continue
            if (at / "eboot.bin").exists() and (at / "sce_sys/param.sfo").exists():
                t = sfo(at / "sce_sys/param.sfo"); put("ps4", at, t.get("TITLE") or tidy(at.name), icon=str(at / "sce_sys/icon0.png")); dirs[:] = []; continue
            dirs[:] = sorted(d for d in dirs if d[:1] != ".")
            mine = [at / f for f in sorted(files) if f[:1] != "." and os.path.splitext(f)[1].lower() in DISCS]
            part = set()                    # files another file already stands for
            for f in mine:
                if f.suffix.lower() in (".cue", ".m3u"):
                    t = (read(f) or "")[:20_000]
                    part |= {(at / n.strip()).name.lower() for n in (re.findall(r'FILE\s+"?(.+?)"?\s+BINARY', t) if f.suffix.lower() == ".cue" else t.splitlines()) if n.strip()}
            for f in mine:
                if f.name.lower() in part: continue
                if kind := which_disc(f):
                    pic = next((str(p) for e in (".jpg", ".png", ".webp") for p in (f.with_suffix(e), DATA / "duckstation/covers" / (f.stem + e), CONF / "PCSX2/covers" / (f.stem + e)) if p.exists()), "")
                    put(kind, f, tidy(f.stem), cover=pic)
    for f in (RPCS3 / "dev_hdd0/game").glob("*/PARAM.SFO"):
        t = sfo(f)
        if t.get("CATEGORY") in ("HG", "DG") and (f.parent / "USRDIR/EBOOT.BIN").exists() and re.fullmatch(r"\w{4,12}", f.parent.name): put("ps3", f.parent, t.get("TITLE") or f.parent.name, title_id=f.parent.name, icon=str(f.parent / "ICON0.PNG"))
    m = re.search(r"^pref-path:\s*(\S.*)$", read(CONF / "Vita3K/config.yml") or "", re.M)
    for at in dict.fromkeys([Path(m[1].strip().strip("\"'")).expanduser()] if m else [DATA / "Vita3K/Vita3K", DATA / "Vita3K"]):
        for f in at.glob("ux0/app/*/sce_sys/param.sfo"):
            i = f.parent.parent.name
            if re.fullmatch(r"\w{4,12}", i): put("vita", f.parent.parent, sfo(f).get("TITLE") or i, title_id=i, icon=str(f.parent / "icon0.png"))
    return out


def emulator(kind):
    return next((p for b in CONSOLES[kind]["bin"] if (p := shutil.which(b))), "")


def sony_games():
    active = set(); past = sony()["played"]
    for d in processes():
        with contextlib.suppress(OSError):
            if m := re.search(r"game\.py\0run\0(ps:\w+:\w+)\0", (d / "cmdline").read_text(errors="replace")): active.add(m[1])
    out = {}
    for i, g in find_sony().items():
        p = past.get(i, {}); icon = g.get("icon", ""); icon = icon if icon and os.path.exists(icon) else ""
        out[i] = blank(id=i, name=g["name"], folder=g["path"] if os.path.isdir(g["path"]) else os.path.dirname(g["path"]), size=os.path.getsize(g["path"]) if os.path.isfile(g["path"]) else 0, cover=g.get("cover", ""), hero=icon, played=p.get("played", 0), minutes=p.get("seconds", 0) // 60, running=i in active,
                       emulator=CONSOLES[g["kind"]]["emulator"], ready=bool(emulator(g["kind"])), **{"from": CONSOLES[g["kind"]]["name"]})
    return out


def consoles():
    out = []
    for k, c in CONSOLES.items():
        need = c.get("bios") or c.get("firm")
        out.append({"id": k, "name": c["name"], "emulator": c["emulator"], "open": emulator(k), "repo": c.get("repo", ""), "aur": c.get("aur", ""), "bios": str(c.get("bios", "")), "firmware": "firm" in c, "set": not need or need.is_dir() and any(f.is_file() and f.stat().st_size > 100_000 for f in need.rglob("*"))})
    return out


def folder(path, add_=True):
    p = Path(urllib.parse.unquote(path[7:]) if path.startswith("file://") else path)
    if add_ and (not p.is_dir() or p in (Path("/"), HOME, Path("/home"), Path("/usr"), Path("/mnt"), Path("/run/media"))): raise Bad("Choose the folder with the games in it, not everything")
    with alone(SONY):
        t = sony(); t["folders"] = [f for f in t["folders"] if f != str(p)] + ([str(p)] if add_ else []); write(SONY, json.dumps(t, indent=1))
    return {"done": True}


def run_sony(app):
    g = find_sony().get(app)
    if not g: raise Bad("The game is gone. Was it moved?")
    exe = emulator(g["kind"]); began = time.time()
    if not exe: raise Bad(f"{CONSOLES[g['kind']]['emulator']} is missing, see Shops")
    try: subprocess.run([exe, *CONSOLES[g["kind"]]["args"](g)])
    finally:
        with alone(SONY):
            t = sony(); p = t["played"].get(app, {}); t["played"][app] = {"played": int(time.time()), "seconds": p.get("seconds", 0) + int(time.time() - began)}; write(SONY, json.dumps(t, indent=1))
    return {"done": True}


def state():
    steam, playing, folders = busy(); dpi = round(scale() * 96)
    games, default, account = steam_games(playing, dpi)
    games = {**games, **own_games(folders, dpi), **heroic_games(folders, dpi), **lutris_games(), **sony_games()}
    return {"found": (STEAM / "config").is_dir(), "running": steam, "account": account, "default": default, "scale": dpi / 96, "consoles": consoles(), "folders": sony()["folders"], "games": sorted(games.values(), key=lambda g: (-g["played"], g["name"].lower())), "tools": installed(),
            "have": {"steam": bool(shutil.which("steam")), "heroic": bool(shutil.which("heroic") or shutil.which("heroic-games-launcher")), "lutris": bool(shutil.which("lutris")), "umu": bool(shutil.which("umu-run")), "aur": shutil.which("paru") or shutil.which("yay") or "", "gamemode": bool(shutil.which("gamemoderun")), "mangohud": bool(shutil.which("mangohud")), "nvidia": bool(shutil.which("prime-run")) and len(list(Path("/sys/class/drm").glob("renderD*") if Path("/sys/class/drm").is_dir() else [])) > 1}}


def save(changes, restart=False):
    """{"games": {appid: {"tool": name, "options": text}}, "default": name}"""
    games = dict(changes.get("games", {}))
    tools = {t["name"]: t for t in installed()}; known = set(tools)
    for app, c in games.items():
        if not (app.isdigit() and app != "0" or app[:4] == "own:" and app[4:] in book() or re.fullmatch(r"heroic:[a-z]+:[\w.-]+", app)): raise Bad("Unknown game")
        if c.get("tool") and c["tool"] not in known: raise Bad(f"{c['tool']} is not installed")
        if re.search(r"[\0\r\n]", c.get("options") or ""): raise Bad("Launch options are one line")
        if app[:4] == "own:":
            try: split_options(c.get("options") or "")
            except ValueError: raise Bad("A quotation mark is missing in the launch options")
    if changes.get("default") and changes["default"] not in known: raise Bad(f"{changes['default']} is not installed")
    others = {a: games.pop(a) for a in list(games) if not a.isdigit()}
    needs = bool(games) or "default" in changes
    steam, playing, _ = busy()
    if needs and not playing and steam and not restart: return {"ask": "steam"}
    for app, c in others.items():
        if app[:4] == "own:":
            with edit() as b: b[app[4:]].update({k: c[k] for k in ("tool", "options") if k in c})
        elif "tool" in c:
            heroic_save(app.split(":", 2)[2], tools.get(c["tool"]))
            if c["tool"]:
                with contextlib.suppress(Bad): look(app, True)
    if not needs: return {"done": True, "restarted": False}
    if playing: raise Bad("A game is running. Close it first, then save.")
    if steam:
        run("steam", "-shutdown", timeout=30)
        for _ in range(60):
            if not busy()[0]: break
            time.sleep(0.5)
        else: raise Bad("Steam did not close. Close it yourself, then save again.")
    try:
        f = STEAM / "config/config.vdf"
        if "default" in changes or any("tool" in c for c in games.values()):
            t = parse(read(f)); m = dig(t, "InstallConfigStore", "Software", "Valve", "Steam", "CompatToolMapping", make=True)
            for app, c in (*games.items(), *([("0", {"tool": changes["default"]})] if "default" in changes else [])):
                if "tool" not in c: continue
                cut(m, app)
                if c["tool"]: m.append([app, [["name", c["tool"]], ["config", ""], ["priority", "75" if app == "0" else "250"]]])
            keep(f, t)
        if any("options" in c for c in games.values()):
            f = local()
            if not f: raise Bad("Sign in to Steam once, then try again")
            t = parse(read(f)); apps = dig(t, "UserLocalConfigStore", "Software", "Valve", "Steam", "apps", make=True)
            for app, c in games.items():
                if "options" not in c: continue
                a = dig(apps, app, make=True)
                if c["options"].strip(): put(a, "LaunchOptions", c["options"].strip())
                else: cut(a, "LaunchOptions")
            keep(f, t)
        # a game that gets its Windows from here also gets the size and letters that fit
        for app, c in games.items():
            if c.get("tool"):
                with contextlib.suppress(Bad): look(app, True)
    finally:
        if steam: start("steam")
    return {"done": True, "restarted": steam}


def keep(f, tree):
    old, first = f.with_name(f.name + ".before-ararya"), f.with_name(f.name + ".first-ararya")
    if not first.exists() and not old.exists(): shutil.copy2(f, first)       # how it was before Ararya ever touched it
    shutil.copy2(f, old)
    text = dump(tree)
    if parse(text) != tree: raise Bad("Steam's settings could not be written safely, so nothing was changed")
    write(f, text)


def start(*a):
    if run("systemd-run", "--user", "--collect", "--quiet", *a).returncode:
        subprocess.Popen(a, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)


def play(app):
    if app.isdigit(): start("steam", f"steam://rungameid/{app}")
    elif app[:4] == "own:" and app[4:] in book():
        if not Path(book()[app[4:]]["exe"]).exists(): raise Bad("The program is gone. Was it moved?")
        if not shutil.which("umu-run"): raise Bad("umu-launcher is missing, see Tools")
        start(sys.executable, "-I", str(Path(__file__).resolve()), "run", app)
    elif m := re.fullmatch(r"heroic:([a-z]+):([\w.-]+)", app): start("xdg-open", f"heroic://launch?appName={m[2]}&runner={m[1]}")
    elif app[:3] == "ps:" and (g := find_sony().get(app)):
        c = CONSOLES[g["kind"]]
        if not emulator(g["kind"]): raise Bad(f"{c['emulator']} is missing, see Shops")
        start(sys.executable, "-I", str(Path(__file__).resolve()), "run", app)
    elif m := re.fullmatch(r"lutris:(\d+)", app): start("lutris", f"lutris:rungameid/{m[1]}")
    else: raise Bad("Unknown game")
    return {"done": True}


# ---- inside the Windows folder: size of the screen in use, and letters without serifs
DESK, SWAP = r"Control Panel\\Desktop", r"Software\\Wine\\Fonts\\Replacements"
LETTERS = ("Segoe UI", "Segoe UI Semibold")


def part(text, section):
    m = re.search(r"^\[" + re.escape(section) + r"\][^\n]*\n(?:#[^\n]*\n)*", text, re.M | re.I)
    if not m: return None
    end = re.search(r"^\[", text[m.end():], re.M)
    return m.end(), m.end() + end.start() if end else len(text)


def reg(text, section, name, new=None, drop=False):
    """reads a value, or returns the text with the value changed"""
    at = part(text, section)
    row = re.compile(r'^"' + re.escape(name) + r'"=([^\n]*)\n?', re.M | re.I)
    body = text[at[0]:at[1]] if at else ""
    if new is None and not drop:
        m = row.search(body); return m[1].strip() if m else ""
    if at is None: return text if drop else text.rstrip("\n") + f'\n\n[{section}] {int(time.time())}\n"{name}"={new}\n'
    body = row.sub("", body)
    return text[:at[0]] + ("" if drop else f'"{name}"={new}\n') + body + text[at[1]:]


def looks(prefix, dpi):
    t = read(prefix / "user.reg")
    return bool(t) and reg(t, DESK, "LogPixels").lower() == f"dword:{dpi:08x}" and reg(t, SWAP, LETTERS[0]) == '"Arial"'


def dress(f, on, dpi):
    t = read(f)
    if not t.startswith("WINE REGISTRY"): raise Bad("Start the game once, so its Windows folder is made")
    t = reg(t, DESK, "LogPixels", f"dword:{dpi:08x}", drop=not on)
    for name in LETTERS: t = reg(t, SWAP, name, '"Arial"' if on else '"Times New Roman"')
    write(f, t)


def look(app, on):
    if app[:4] == "own:":        # put in at every start
        with edit() as b:
            if app[4:] not in b: raise Bad("Unknown game")
            b[app[4:]]["look"] = on
        return {"done": True}
    if app[:7] == "heroic:":
        g = heroic_games(set(), 96).get(app); prefix = Path(g["prefix"]) if g and g["prefix"] else None
    else: prefix = next((p for lib in libraries() if (p := lib / "steamapps/compatdata" / app / "pfx").is_dir()), None) if app.isdigit() else None
    if not prefix: raise Bad("Start the game once, so its Windows folder is made")
    _, playing, folders = busy()
    if app in playing or os.path.realpath(prefix) in folders: raise Bad("The game is running. Close it first.")
    dress(prefix / "user.reg", on, round(scale() * 96))
    return {"done": True}


# ---- more builds of Proton
def fetch(url, limit=20_000_000):
    if not url.startswith(("https://", "http://127.0.0.1:")): raise Bad("Not a safe address")
    try:
        with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "Ararya-Shell"}), timeout=25) as r: return r.read(limit)
    except urllib.error.HTTPError as e: raise Bad("Too many questions for now. Try again in an hour." if e.code in (403, 429) else f"The server answered {e.code}")
    except OSError: raise Bad("No answer. Check the internet connection")


def releases(source):
    out = []
    for r in json.loads(fetch(SOURCES[source]["url"])):
        files = {a["name"]: a for a in r.get("assets", [])}
        packs = [n for n in files if re.search(r"\.tar\.(gz|xz|zst)$", n) and not re.search(r"arm64|aarch64|x86_64_v\d|llvm", n)]
        for n in packs[:1]:
            stem = re.sub(r"\.tar\.\w+$", "", n)
            check = next((files[c]["browser_download_url"] for c in (stem + ".sha512sum", n + ".sha512sum", n + ".sha512") if c in files), "")
            if check: out.append({"source": source, "tag": r["tag_name"], "date": r["published_at"], "size": files[n]["size"], "file": n, "url": files[n]["browser_download_url"], "check": check, "test": bool(r.get("prerelease"))})
    return ([x for x in out if not x["test"]] or out)[:8]


def catalog(fresh=False):
    f = CACHE / "releases.json"
    try: old = json.loads(f.read_text())
    except (OSError, ValueError): old = {}
    errors = {}
    ask = list(SOURCES) if fresh or not old or time.time() - f.stat().st_mtime > 3600 else [s for s in SOURCES if not old.get(s)]
    if ask:
        def one(s):
            try: return s, releases(s)
            except (Bad, ValueError, KeyError, TypeError) as e: errors[s] = str(e) if isinstance(e, Bad) else "The list could not be read"; return s, old.get(s, [])
        with concurrent.futures.ThreadPoolExecutor(3) as pool: old = {**old, **dict(pool.map(one, ask))}
        if not any(old.values()): raise Bad(next(iter(errors.values()), "Nothing found"))
        if len(errors) < len(ask): write(f, json.dumps(old))
    mine = installed()
    for rows in old.values():
        for r in rows: r["have"] = next((t["name"] for t in mine if t["own"] and (t["tag"] == r["tag"] or os.path.basename(t["path"]) in (r["tag"], re.sub(r"\.tar\.\w+$", "", r["file"])))), "")
    return {"sources": [{"id": k, "name": v["name"], "note": v["note"], "why": errors.get(k, ""), "rows": old.get(k, [])} for k, v in SOURCES.items()]}


def get(source, tag):
    r = next((x for s in catalog()["sources"] if s["id"] == source for x in s["rows"] if x["tag"] == tag), None)
    if not r: raise Bad("This version is gone. Refresh the list.")
    if r["have"]: raise Bad("Already installed")
    if not r["url"].startswith(("https://", "http://127.0.0.1:")) or r["size"] > BIG: raise Bad("Not a safe download")
    if not (STEAM / "config").is_dir(): raise Bad("Start Steam once first")
    TOOLS.mkdir(parents=True, exist_ok=True)
    if shutil.disk_usage(TOOLS).free < r["size"] * 6: raise Bad("Not enough space on the disk")
    for d in TOOLS.glob(".ararya-*"):       # left by a computer that went off
        if time.time() - d.stat().st_mtime > 86400: shutil.rmtree(d, ignore_errors=True)
    room = Path(tempfile.mkdtemp(prefix=".ararya-", dir=TOOLS)); tar = None
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))
    try:
        want = re.search(rb"\b[0-9a-fA-F]{128}\b", fetch(r["check"], 10_000))
        if not want: raise Bad("The checksum is missing, so this was not installed")
        pack, sha, n, shown, t0 = room / "pack", hashlib.sha512(), 0, 0.0, time.time()
        try:
            with urllib.request.urlopen(urllib.request.Request(r["url"], headers={"User-Agent": "Ararya-Shell"}), timeout=30) as web, open(pack, "wb") as out:
                while b := web.read(1 << 18):
                    out.write(b); sha.update(b); n += len(b)
                    if n > r["size"] + 1000: raise Bad("The file is larger than it should be")
                    if time.time() - shown > 0.4: shown = time.time(); say(step="load", part=n / r["size"], speed=n / max(0.1, shown - t0))
        except OSError: raise Bad("The download stopped. Check the internet connection")
        if sha.hexdigest() != want[0].decode().lower(): raise Bad("The file does not match its checksum, so it was not installed")
        say(step="open")
        (room / "in").mkdir()
        tar = subprocess.Popen(["tar", "-xf", str(pack), "-C", str(room / "in"), "--no-same-owner"], stdin=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if tar.wait(): raise Bad("The file could not be unpacked")
        pack.unlink()
        inside = list((room / "in").iterdir())
        if len(inside) != 1 or inside[0].is_symlink() or not (inside[0] / "compatibilitytool.vdf").exists() or not (inside[0] / "proton").exists(): raise Bad("This is not a build of Proton")
        home = inside[0]
        if (TOOLS / home.name).exists(): raise Bad("Already installed")
        # every new Windows folder is copied from this one
        for f in (home / "files/share/default_pfx/user.reg", home / "dist/share/default_pfx/user.reg"):
            if f.is_file() and not f.is_symlink():
                with contextlib.suppress(Bad): dress(f, True, round(scale() * 96))
        (home / ".ararya").write_text(json.dumps({"source": source, "tag": tag}))
        home.rename(TOOLS / home.name)
    finally:
        if tar and tar.poll() is None: tar.kill(); tar.wait()
        shutil.rmtree(room, ignore_errors=True)
    return {"done": True, "name": home.name, "steam": busy()[0]}


def drop(name):
    t = next((x for x in installed() if x["own"] and x["name"] == name), None)
    if not t or Path(t["path"]).parent != TOOLS: raise Bad("Not installed here")
    s = state(); used = [g["name"] for g in s["games"] if g["tool"] == name]
    if used or s["default"] == name: raise Bad(f"{used[0] if used else 'Every other game'} uses it. Choose another one there first.")
    if run("gio", "trash", t["path"]).returncode: raise Bad("It could not be moved to the trash")
    return {"done": True}


# ---- GameMode and MangoHud
HUD = CONF / "MangoHud/MangoHud.conf"
MODE = CONF / "gamemode.ini"
SHOWN = {"fps": True, "frametime": True, "frame_timing": True, "gpu_stats": True, "cpu_stats": True, "gpu_temp": False, "cpu_temp": False, "gpu_power": False, "vram": False, "ram": False, "battery": False, "time": False, "gamemode": False, "resolution": False, "horizontal": False, "hud_compact": False}
VALUES = {"position": ("top-left", r"(top|bottom)-(left|center|right)|middle-(left|right)"), "font_size": ("24", r"\d{1,2}"), "fps_limit": ("0", r"\d{1,3}"), "background_alpha": ("0.5", r"0(\.\d+)?|1(\.0)?")}


def lines(text, key):
    return re.findall(rf"^[ \t]*{key}[ \t]*(?:=[ \t]*([^\n#]*))?(?:#[^\n]*)?$", text, re.M)


def hud():
    t = read(HUD); out = {}
    for k, on in SHOWN.items(): got = lines(t, k); out[k] = got[-1].strip() != "0" if got else on
    for k, (other, _) in VALUES.items(): got = lines(t, k); out[k] = got[-1].strip() if got and got[-1].strip() else other
    return out


def mangohud(new):
    t = read(HUD) or "# Written by Ararya Game. Lines of your own stay.\n"
    for k, v in new.items():
        if k in SHOWN: row = (k if v else f"{k}=0") if bool(v) != SHOWN[k] or SHOWN[k] else ""
        elif k in VALUES and re.fullmatch(VALUES[k][1], str(v)): row = f"{k}={v}"
        else: raise Bad("Unknown setting")
        t = re.sub(rf"^[ \t]*{k}[ \t]*(=[^\n]*|#[^\n]*)?(\n|\Z)", "", t, flags=re.M)
        if row: t = t.rstrip("\n") + f"\n{row}\n"
    write(HUD, t); return perf()


def option(section, key):
    m = re.search(rf"^\[{section}\][^\n]*\n(.*?)(?=^\[|\Z)", read(MODE), re.M | re.S)
    got = lines(m[1], key) if m else []
    return got[-1].strip() if got else ""


def governor():
    return read(Path("/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor")).strip()


def gamemode(new):
    t = read(MODE) or "; Written by Ararya Game. Lines of your own stay.\n"
    rows = {"speed": ("desiredgov", "" if new.get("speed") else governor() or "powersave"), "first": ("renice", "10" if new.get("first") else ""), "awake": ("inhibit_screensaver", "" if new.get("awake") else "0")}
    for k in new:
        if k not in rows: raise Bad("Unknown setting")
        key, v = rows[k]
        m = re.search(r"^\[general\][^\n]*\n", t, re.M)
        if not m: t = t.rstrip("\n") + "\n\n[general]\n"; m = re.search(r"^\[general\][^\n]*\n", t, re.M)
        end = re.search(r"^\[", t[m.end():], re.M); stop = m.end() + end.start() if end else len(t)
        body = re.sub(rf"^[ \t]*{key}[ \t]*=[^\n]*(\n|\Z)", "", t[m.end():stop], flags=re.M)
        t = t[:m.end()] + (f"{key}={v}\n" if v else "") + body + t[stop:]
    write(MODE, t); return perf()


def perf():
    import grp
    try: g = grp.getgrnam("gamemode"); member = g.gr_gid in os.getgroups() or os.environ.get("USER", "") in g.gr_mem
    except KeyError: member = True
    gov = option("general", "desiredgov")
    on = shutil.which("gamemoded") and "is active" in run("gamemoded", "-s", timeout=5).stdout
    return {"gamemode": {"have": bool(shutil.which("gamemoded")), "active": bool(on), "member": member, "speed": gov in ("", "performance"), "first": option("general", "renice") not in ("", "0"), "awake": option("general", "inhibit_screensaver") != "0"},
            "hud": {"have": bool(shutil.which("mangohud")), "try": bool(shutil.which("vkcube")), **hud()}}


def main():
    what, *a = sys.argv[1:] or ["state"]
    try:
        r = {"state": state, "save": lambda: save(json.loads(a[0]), "restart" in a[1:]), "look": lambda: look(a[0], a[1] == "on"), "play": lambda: play(a[0]), "add": lambda: add(*a[:2]), "forget": lambda: forget(a[0], "all" in a[1:]), "stop": lambda: stop(a[0]), "set": lambda: change(a[0], json.loads(a[1])), "run": lambda: (run_sony if a[0][:3] == "ps:" else run_own)(a[0]), "folder": lambda: folder(a[0]), "unfolder": lambda: folder(a[0], False), "tools": lambda: {"tools": installed(True)}, "catalog": lambda: catalog("fresh" in a),
             "get": lambda: get(a[0], a[1]), "drop": lambda: drop(a[0]), "perf": perf, "mangohud": lambda: mangohud(json.loads(a[0])), "gamemode": lambda: gamemode(json.loads(a[0]))}[what]()
    except (Bad, OSError, ValueError, LookupError, subprocess.SubprocessError) as e:
        r = {"error": str(e) if isinstance(e, Bad) else f"That did not work: {e}"}
    print(json.dumps(r))


if __name__ == "__main__":
    main()
