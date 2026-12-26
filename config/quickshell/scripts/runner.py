#!/usr/bin/env python3
"""Ararya Runner: opens Windows programs, Android apps and, as far as Darling gets, macOS apps with a double click.
  runner.py open [FILE]            what a double click does: starts a program it knows, or shows the window
  runner.py look FILE              what is in the file (JSON)
  runner.py list                   your programs and what is missing (JSON)
  runner.py run FILE [JSON]        starts a file. {layer: wine|proton, machine, api, accept}
  runner.py enable WAY [JSON]      turns on wine, proton, android or mac: each is off until you say yes. {accept: the terms of Google, api}. Answers {needs: packages} when those come first
  runner.py disable WAY            turns it off again; what was fetched stays
  runner.py direct on|off|get      DirectX through Vulkan (DXVK, VKD3D-Proton) for Wine
  runner.py start ID | stop ID | remove ID | set ID JSON | clear ID
  runner.py parts ID VERB          gets a part a Windows program lacks (winetricks), and starts it again
  runner.py quit                   closes every Windows program, also those that hang
  runner.py fresh wine|proton      a new Windows; the old one goes to the trash
  runner.py watch                  what runs right now, as JSON, whenever it changes
  runner.py picture FILE OUT       the icon in a file as PNG, for previews in Files
  runner.py default [on]           whether a double click comes here
Programs run by Wine share one Windows in ~/.local/share/ararya/runner/wine, those run by Proton another one. Android apps go to a machine of Ararya Emulator.
macOS apps are copied out of their .dmg to runner/apps and started by Darling, which has a small macOS in runner/mac."""
import contextlib, fcntl, hashlib, json, os, re, shlex, shutil, tempfile, signal, struct, subprocess, sys, time, zipfile
from pathlib import Path
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE)); sys.dont_write_bytecode = True
import game, peek
HOME = Path.home()
DATA = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share")
ROOT = DATA / "ararya/runner"
BOOK, PICS, MENU = ROOT / "programs.json", ROOT / "icons", DATA / "applications"
RUN = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}") / "ararya-runner"
TYPES = ["application/x-ararya-program", "application/vnd.microsoft.portable-executable", "application/x-ms-dos-executable", "application/x-msdownload", "application/x-msi", "application/vnd.android.package-archive", "application/x-apple-diskimage"]
KINDS = {".exe": "windows", ".msi": "windows", ".apk": "android", ".dmg": "mac", ".pkg": "mac"}
# a file Windows programs often lack, and what winetricks calls the package it is in
PARTS = [(r"(vcruntime|msvcp|mfc|vcomp|concrt)14\d", "vcrun2022", "Visual C++ 2015-2022"), (r"(msvcr|msvcp|mfc|vcomp)120", "vcrun2013", "Visual C++ 2013"), (r"(msvcr|msvcp|mfc|vcomp)110", "vcrun2012", "Visual C++ 2012"), (r"(msvcr|msvcp|mfc|vcomp)100", "vcrun2010", "Visual C++ 2010"),
    (r"(msvcr|msvcp|mfc)90", "vcrun2008", "Visual C++ 2008"), (r"mfc42", "mfc42", "Visual C++ 6"), (r"msvbvm60", "vb6run", "Visual Basic 6"), (r"d3dx9_\d+", "d3dx9", "DirectX 9"), (r"d3dx10_\d+", "d3dx10", "DirectX 10"), (r"d3dx11_\d+", "d3dx11_43", "DirectX 11"), (r"d3dcompiler_47", "d3dcompiler_47", "the DirectX compiler"), (r"xinput1_\d", "xinput", "controllers")]
SERVANTS = {"wineserver", "services.exe", "winedevice.exe", "explorer.exe", "plugplay.exe", "svchost.exe", "rpcss.exe", "tabtip.exe", "conhost.exe"}


class Bad(Exception): pass
def book(): return game.table(BOOK)
@contextlib.contextmanager
def edit():
    ROOT.mkdir(parents=True, exist_ok=True)
    with open(ROOT / ".lock", "w") as l:
        fcntl.flock(l, fcntl.LOCK_EX); b = book(); yield b; game.write(BOOK, json.dumps(b, indent=1, ensure_ascii=False))
def slug(t): return re.sub(r"[^a-z0-9]+", "-", t.lower()).strip("-")[:40] or "program"
def path(t):
    import urllib.parse
    p = Path(urllib.parse.unquote(t[7:]) if t.startswith("file://") else t).expanduser(); p = Path(os.path.abspath(p))
    if p.suffix.lower() not in KINDS: raise Bad("This opens Windows programs (.exe, .msi), Android apps (.apk) and macOS apps (.dmg, .pkg). Is it in a .zip or .rar? Unpack that first")
    if not p.is_file(): raise Bad("The file is not there any more")
    return p
def known(p): return next((k for k, g in book().items() if g.get("exe") == str(p)), "")
def key(p): return known(p) or slug(p.stem) + "-" + hashlib.sha1(str(p).encode()).hexdigest()[:6]
def missing(packs):
    try: return subprocess.run(["pacman", "-T", *packs], capture_output=True, text=True, timeout=20).stdout.split() if packs else []
    except (OSError, subprocess.SubprocessError): return []
def lacking(layer): return [] if layer == "android" else (["darling-bin"] if not shutil.which("darling") else []) if layer == "mac" else (["umu-launcher"] if not shutil.which("umu-run") else []) if layer == "proton" else ([] if shutil.which("wine") else ["wine"]) + missing(["wine-mono", "wine-gecko"])


# ---- the ways to open something. All are off until somebody turns them on, one by one
WAYS = {"wine": "Windows programs", "proton": "Windows games", "android": "Android apps", "mac": "macOS apps"}
ON = ROOT / "on.json"
def turned():
    try: return [w for w in json.loads(game.read(ON) or "[]") if w in WAYS]
    except ValueError: return []
def turn(way, on):
    ROOT.mkdir(parents=True, exist_ok=True)
    with open(ROOT / ".lock", "w") as l: fcntl.flock(l, fcntl.LOCK_EX); game.write(ON, json.dumps([w for w in WAYS if (on if w == way else w in turned())]))
def on(way): return way in turned() and not lacking(way)
def cards():
    """the driver each graphics card runs on. A card is never moved to another driver from here"""
    out = []
    for d in Path("/sys/bus/pci/devices").glob("*"):
        with contextlib.suppress(OSError):
            if (d / "class").read_text().startswith("0x03"): out.append((d / "driver").resolve(strict=True).name)
    return out
def extras(way):
    """Vulkan, which draws DirectX. Programs that open small 32-bit games in Proton need it twice"""
    drivers = {"nvidia": "nvidia-utils", "nouveau": "vulkan-nouveau", "i915": "vulkan-intel", "xe": "vulkan-intel", "amdgpu": "vulkan-radeon", "radeon": "vulkan-radeon"}
    p = ["vulkan-icd-loader", *dict.fromkeys(drivers[c] for c in cards() if c in drivers)]
    return [*p, "vulkan-tools", "winetricks"] if way == "wine" else [*p, *("lib32-" + x for x in p), "vulkan-tools"] if way == "proton" else []
def vulkan():
    """a real graphics card with Vulkan 1.3, which DXVK needs"""
    try: t = subprocess.run(["vulkaninfo", "--summary"], capture_output=True, text=True, errors="replace", timeout=25).stdout
    except (OSError, subprocess.SubprocessError): return False
    for b in re.split(r"(?m)^GPU\d+:", t)[1:]:
        v = re.search(r"apiVersion\s*=\s*(\d+)\.(\d+)", b)
        if v and (int(v[1]), int(v[2])) >= (1, 3) and "TYPE_CPU" not in b: return True
    return False
def direct(): t = game.read(room("wine") / "user.reg"); return all(re.search(rf'"\*?{d}"="native', t) for d in ("d3d11", "d3d12"))
def weigh(packs):
    """what pacman would fetch, with everything they pull in"""
    try: r = subprocess.run(["pacman", "-S", "--needed", "-p", "--print-format", "%s", *packs], capture_output=True, text=True, timeout=20)
    except (OSError, subprocess.SubprocessError): return 0
    return 0 if r.returncode else sum(int(x) for x in r.stdout.split() if x.isdigit())
def helper(): return next((h for h in ("yay", "paru") if shutil.which(h)), "")
def ways():
    out = {}; have = phones()
    for w, name in WAYS.items():
        need = lacking(w); packs = list(dict.fromkeys(need + missing(extras(w)))); is_on = w in turned() and not need; gets = []; trouble = ""
        if not is_on:
            if packs and w != "mac":
                n = weigh(packs); gets.append(dict(what=", ".join(packs), source="the packages of Arch", size=n))
                if w == "proton" and not n and not re.search(r"(?m)^\[multilib\]", game.read(Path(os.environ.get("ARARYA_PACMAN_CONF", "/etc/pacman.conf")))): trouble = "multilib"
            if w == "wine" and not direct(): gets.append(dict(what="DXVK and VKD3D-Proton: DirectX 8 to 12, drawn by your graphics card through Vulkan", source="GitHub", size=24_500_000))
            if w == "proton" and not (room(w) / "user.reg").exists():
                own = any(t["own"] for t in game.installed()); gets.append(dict(what="The Linux runtime of Steam" if own else "Proton, with DXVK and VKD3D-Proton in it, and the Linux runtime of Steam", source="Valve" if own else "GitHub and Valve", size=195_000_000 if own else 700_000_000))
            if w == "mac" and need: gets.append(dict(what="Darling (darling-bin)", source="the AUR", size=118_000_000)); trouble = "" if helper() else "helper"
            if w == "android" and not have and not os.access("/dev/kvm", os.W_OK): trouble = "kvm"
        out[w] = dict(on=is_on, name=name, gets=gets, needs=packs, trouble=trouble, phones=len(have) if w == "android" else 0)
    return out
OFF = lambda way: f"{WAYS[way]} are turned off. Turn them on in Ararya Runner first"
def enable(way, o):
    if way not in WAYS: raise Bad("There is no such way")
    d = ways()[way]
    if d["trouble"]: raise Bad({"multilib": "Games need the 32-bit packages of Arch, which are off. Turn them on in Ararya Game, under Tools", "helper": "Darling comes from the AUR. That needs yay or paru", "kvm": "Android needs virtualization, which is off or missing here. It can often be turned on in the BIOS"}[d["trouble"]])
    if d["needs"]: return {"needs": d["needs"], "way": way}
    if way == "mac" or way == "android" and phones(): turn(way, True); return {"done": True, "on": True}
    if way == "android" and not o.get("accept"): raise Bad("Google asks you to accept the terms of the Android SDK first")
    return begin("way-" + way, WAYS[way], "", way, "", json.dumps({"way": way, "o": {x: o[x] for x in ("api", "accept") if x in o}}))
def disable(way):
    if way not in WAYS: raise Bad("There is no such way")
    if used(way): raise Bad("Close its programs first")
    turn(way, False); return {"done": True}
def work_way(k, way, o):
    words = "On. A double click opens them now"
    if way == "android": phone(k, {}, o)
    else:
        with open(RUN / f"{k}.log", "ab") as log:
            ready(k, way, log)
            if way == "wine" and not direct(): words = dress_up(k, log) or words
    if status(k).get("stopped"): raise Bad("Stopped")
    turn(way, True); put(k, step="done", words=words, end=time.time()); tell(WAYS[way], words)
def dress_up(k, log):
    """DXVK and VKD3D-Proton in the Windows of Wine. Without them Wine draws DirectX by itself, only slower"""
    if not vulkan(): return "On. This graphics card has no Vulkan 1.3, so Wine draws DirectX by itself, which is slower"
    if not shutil.which("winetricks"): return "On, without DXVK: winetricks is not installed"
    for verb, name in (("dxvk", "DXVK"), ("vkd3d", "VKD3D-Proton")):
        put(k, step="fetch", words=f"Getting {name} for DirectX", part_done=-1)
        if ran(k, ["winetricks", "-q", verb], env("wine", k), log, HOME): return f"On, but {name} could not be fetched. 3D programs are slower until you get it in Settings"
    with contextlib.suppress(OSError, subprocess.SubprocessError): subprocess.run(["wineserver", "-w"], env=env("wine", k), timeout=60)      # it writes the registry when it leaves
    return "" if direct() else "On, but DXVK did not settle in. 3D programs are slower until you get it in Settings"
def directx(what):
    f = ROOT / "nodx"
    if what == "off": ROOT.mkdir(parents=True, exist_ok=True); f.touch(); return {"done": True}
    if not on("wine"): raise Bad(OFF("wine"))
    if used("wine"): raise Bad("Close its programs first")
    f.unlink(missing_ok=True)
    if what == "on" and direct(): return {"done": True}
    if m := missing(extras("wine")): return {"needs": m, "way": "wine"}
    return begin("way-wine", "DirectX", "", "wine", "", json.dumps({"way": "wine", "o": {}}))


# ---- what goes on: one file for each start, written by the process that looks after it
def status(k):
    try: return json.loads((RUN / f"{k}.json").read_text())
    except (OSError, ValueError): return {}
def busy(s):
    try: return bool(s.get("pid")) and not s.get("end") and b"runner.py" in Path(f"/proc/{s['pid']}/cmdline").read_bytes()
    except OSError: return False
def put(k, **new):
    RUN.mkdir(mode=0o700, parents=True, exist_ok=True); s = status(k) | new; t = RUN / f"{k}.new{os.getpid()}"; t.write_text(json.dumps(s)); t.replace(RUN / f"{k}.json")
def all_status():
    out = {}
    for f in RUN.glob("*.json") if RUN.is_dir() else []:
        s = status(f.stem)
        if s and not s.get("end") and not busy(s): s |= {"end": time.time(), "step": "failed", "words": "It ended unexpectedly"}
        if s: out[f.stem] = s
    return out
def watch():
    was = None
    while os.getppid() != 1:
        now = all_status()
        if now != was: was = now; print(json.dumps(now), flush=True)
        time.sleep(.3)
def tell(title, words, icon=""):
    with contextlib.suppress(OSError, subprocess.TimeoutExpired): subprocess.run(["notify-send", "-a", "Ararya Runner", *(["-i", icon] if icon else []), title, words.replace("<", " ").replace("&", " ")], timeout=5, capture_output=True)
def alone(*a):
    subprocess.Popen([sys.executable, "-I", __file__, *a], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True, cwd=HOME)


# ---- the file somebody clicked
def picture(k, b):
    ext = ".png" if b[:4] == b"\x89PNG" else ".webp" if b[:4] == b"RIFF" else ""
    if not ext: return ""
    f = PICS / (k + ext); f.parent.mkdir(parents=True, exist_ok=True); f.write_bytes(b); mine = {g.get("icon") for g in book().values()}
    for x in PICS.iterdir():                 # of files that were only looked at
        if str(x) not in mine and time.time() - x.stat().st_mtime > 86400: x.unlink(missing_ok=True)
    return str(f)
def look(p):
    k = key(p); kind = KINDS[p.suffix.lower()]; out = dict(id=k, file=str(p), kind=kind, size=p.stat().st_size, known=bool(known(p)), site="", trouble="")
    with contextlib.suppress(OSError, ValueError):
        import urllib.parse; out["site"] = urllib.parse.urlsplit(os.getxattr(p, "user.xdg.origin.url").decode()).hostname or ""
    try: d = {"windows": peek.windows, "android": peek.android, "mac": peek.mac}[kind](p)
    except (ValueError, IndexError, KeyError, struct.error, UnicodeError, zipfile.BadZipFile, NotImplementedError, RuntimeError, subprocess.SubprocessError) as e: raise Bad("This disk image is locked with a password. Runner can not open those" if str(e) == "locked" else "This file is broken, or it is not what its name says. Try to download it again")
    d["icon"] = picture(k, d["icon"]); d["name"] = " ".join(d["name"].split())[:80]
    if kind == "windows":
        w = turned(); d["layer"] = "proton" if "proton" in w and (d["game"] or "wine" not in w) or d["game"] and not w else "wine"
        if d["chip"] in ("arm", "arm64", "other"): out["trouble"] = "This program is made for computers with an ARM processor. Look for the x64 or 64-bit download"
        if d["chip"] == "dos": out["trouble"] = "This is a program for MS-DOS. DOSBox runs those"
    elif kind == "mac":
        d["layer"] = "mac"; out["setup"] = True
        if not d["app"] and not d["pkg"]: out["trouble"] = "There is no app in this disk image, only files. Open it with Ark to get them"
        elif d["chips"] and not {"x64", "x86"} & set(d["chips"]): out["trouble"] = "This app is made for " + ("Macs with an Apple chip. Look for the Intel or Universal download" if "arm64" in d["chips"] else "very old Macs with a PowerPC processor")
    else: d |= {"api": "30" if d["chips"] and not {"x86_64", "x86", "arm64-v8a"} & set(d["chips"]) else "34"}
    return out | d
def phones():
    import emu; out = []
    for f in sorted(emu.ROOT.glob("*/machine.json")):
        with contextlib.suppress(OSError, ValueError, emu.Stop):
            m = emu.read(f.parent.name)
            if m["kind"] == "android": out.append({"name": f.parent.name, "api": float(m["api"]), "on": bool(emu.droid().alive(f.parent.name))})
    return sorted(out, key=lambda m: not m["on"])
def listing():
    rows = [dict(g, id=k, missing=not Path(g["exe"]).exists() if g["kind"] != "android" else g["machine"] not in {m["name"] for m in phones()}) for k, g in book().items()]
    return dict(programs=sorted(rows, key=lambda g: (-g.get("played", 0), g["name"].lower())), ways=ways(), helper=helper(), direct=direct() and not (ROOT / "nodx").exists(), tricks=bool(shutil.which("winetricks")), phones=phones(), default=default(), scale=round(game.scale() * 100), look=not (ROOT / "small").exists(),
        rooms={r: (ROOT / r / ("user.reg" if r != "mac" else "")).exists() for r in ("wine", "proton", "mac")})


# ---- Windows
def room(layer): return ROOT / layer
def env(layer, k=""):
    e = os.environ | {"WINEPREFIX": str(room(layer)), "WINEDLLOVERRIDES": "winemenubuilder.exe=d" + (";d3d8,d3d9,d3d10core,d3d11,dxgi,d3d12,d3d12core=b" if layer == "wine" and (ROOT / "nodx").exists() else ""), "WINEDEBUG": os.environ.get("WINEDEBUG", "fixme-all"), "ARARYA_RUN": k}
    if layer == "proton":
        tool = next((t["path"] for t in game.installed() if t["own"]), ""); e |= {"GAMEID": "umu-default"} | ({"PROTONPATH": tool} if tool else {})
    return e
def wine(layer): return ["umu-run"] if layer == "proton" else ["wine"]
def used(layer, but=""): return any(busy(s) and s.get("layer") == layer and k != but for k, s in all_status().items())
def ready(k, layer, log):
    """makes Windows the first time, and fits its letters to the screen while nothing uses it"""
    at = room(layer); at.parent.mkdir(parents=True, exist_ok=True)
    with open(ROOT / f".{layer}", "w") as l:
        fcntl.flock(l, fcntl.LOCK_EX)
        if not (at / "user.reg").exists():
            put(k, step="prepare", words="Setting up Windows. Only this once" if layer == "wine" else "Getting Proton and setting up Windows. Only this once, it can take some minutes")
            if shutil.disk_usage(ROOT).free < (2 if layer == "wine" else 4) * 1_000_000_000: raise Bad("The disk is almost full. Make room in Ararya Disks first")
            at.mkdir(exist_ok=True)
            subprocess.run(["wineboot", "-i"] if layer == "wine" else ["umu-run", ""], env=env(layer, k), stdout=log, stderr=log, stdin=subprocess.DEVNULL, timeout=1800)
            if layer == "wine": subprocess.run(["wineserver", "-w"], env=env(layer), timeout=120)
            if not (at / "user.reg").exists(): raise Bad("Windows could not be set up. Is the disk full, or the internet away?")
            if layer == "wine" and not k.startswith("way-"): dress_up(k, log)      # after starting over
        if not used(layer, k):
            on = not (ROOT / "small").exists(); dpi = round(game.scale() * 96)
            if game.looks(at, dpi) != on:
                if layer == "wine": subprocess.run(["wineserver", "-k"], env=env(layer), capture_output=True); time.sleep(.3)
                with contextlib.suppress(game.Bad): game.dress(at / "user.reg", on, dpi)
def drive(layer): r = room(layer); return r / "drive_c" if (r / "drive_c").is_dir() else r / "pfx/drive_c"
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
def adopt(layer, before, exes):
    """new shortcuts become programs in the menu here. Without shortcuts, the largest new program does"""
    new = []
    for f, t in links(layer).items():
        if before.get(f) == t or DULL.search(f.stem): continue
        with contextlib.suppress(OSError, ValueError, IndexError, struct.error):
            target, args, folder = shortcut(f.read_bytes()); exe = unix(layer, target)
            if exe and exe.suffix.lower() == ".exe" and exe.is_file(): new.append((f.stem, exe, args, unix(layer, folder) if folder else None))
    if not new:
        fresh = [f for f in programs(layer) if f not in exes and not DULL.search(f.stem)]
        for exe in sorted(fresh, key=lambda f: -f.stat().st_size)[:1]:
            name = exe.stem
            with contextlib.suppress(ValueError, OSError, struct.error): name = peek.windows(exe)["name"]
            new.append((name, exe, "", None))
    out = []
    for name, exe, args, folder in new:
        with edit() as b:
            old = next((k for k, g in b.items() if g.get("exe") == str(exe) and g.get("args", "") == args), "")
            k = old or next(x for n in range(1, 999) if (x := slug(name) + (f"-{n}" if n > 1 else "")) not in b)
            icon = b""
            with contextlib.suppress(ValueError, OSError, struct.error): icon = peek.windows(exe)["icon"]
            b[k] = b.get(k, {}) | dict(name=name[:80], kind="windows", exe=str(exe), args=args, folder=str(folder or exe.parent), layer=layer, icon=picture(k, icon), installed=True, menu=True, added=int(time.time())); g = b[k]
        menu(k, g)
        if k not in out: out.append(k)
    return out
def menu(k, g):
    f = MENU / f"ararya-run-{k}.desktop"
    if not g or not g.get("menu"): f.unlink(missing_ok=True)
    else:
        one = lambda s: re.sub(r"[\x00-\x1f]", " ", s).replace("\\", "\\\\")
        kind = {"windows": "Windows program", "mac": "macOS app"}.get(g["kind"], "Android app")
        sign = {"windows": "application-x-ms-dos-executable", "mac": "computer"}.get(g["kind"], "smartphone"); words = {"windows": "windows;exe;", "mac": "macos;dmg;"}.get(g["kind"], "android;apk;"); f.parent.mkdir(parents=True, exist_ok=True)
        f.write_text(f"[Desktop Entry]\nType=Application\nName={one(g['name'])}\nComment={kind}, opened by Ararya Runner\nExec=sh -c \"exec python3 -I ~/.config/quickshell/scripts/runner.py start {k}\"\nIcon={one(g.get('icon') or sign)}\nCategories=Utility;\nKeywords={words}\n" + (f"StartupWMClass={one(Path(g['exe']).name.lower())}\n" if g["kind"] == "windows" else ""))
    subprocess.run(["update-desktop-database", "-q", str(MENU)], capture_output=True) if shutil.which("update-desktop-database") else None
def why(log, code, took, chip=""):
    """in plain words, and the part it lacks"""
    t = log.read_text(errors="replace")[-200_000:]
    for dll in re.findall(r"Library (\S+?)(?:\.dll)? \(which is needed by", t, re.I):
        for rule, verb, name in PARTS:
            if re.fullmatch(rule + r"\w*", dll, re.I): return f"It needs {name}, which is not here yet", {"verb": verb, "name": name}
    if m := re.search(r"Library (\S+) \(which is needed by", t): return f"It needs {m[1]}, a file that should come with the program. Install it again, or get all of its files", None
    if re.search(r"Bad EXE format|not a valid Win32", t, re.I): return "This file is broken, or it is for another kind of computer", None
    return ("It closed right away" if took < 8 else f"It stopped with an error ({code})"), None
def ran(k, cmd, e, log, cwd, each=None):
    p = subprocess.Popen(cmd, env=e, stdin=subprocess.DEVNULL, stdout=log, stderr=log, cwd=cwd if Path(cwd).is_dir() else HOME, start_new_session=True); n = 0
    while p.poll() is None:
        time.sleep(.25); n += 1
        if each and n % 12 == 0: each()
    return p.returncode
def work_windows(k, g, setup):
    layer = g["layer"]; f = RUN / f"{k}.log"; began = time.time(); new = []
    if lacking(layer): raise Bad("Wine is not installed yet" if layer == "wine" else "umu-launcher is not installed yet")
    with open(f, "ab") as log:
        ready(k, layer, log); before, exes = links(layer), programs(layer) if setup else {}
        exe = Path(g["exe"]); cmd = [*wine(layer), *(["msiexec", "/i"] if exe.suffix.lower() == ".msi" else []), str(exe), *split(g.get("args", ""))]
        put(k, step="install" if setup else "run", words="Follow the steps in its window" if setup else "Running"); t = time.time()
        code = ran(k, cmd, env(layer, k), log, g.get("folder") or exe.parent); took = time.time() - t
        if setup:
            put(k, step="install", words="Looking what is new")
            for _ in range(60):                     # many installers hand over to a second program
                time.sleep(.5)
                if not mates(k): break
                put(k, words="Follow the steps in its window")
            new = adopt(layer, before, exes)
    if status(k).get("stopped"): return put(k, step="done", words="Closed", end=time.time())
    if setup and new:
        names = [book()[x]["name"] for x in new]; put(k, step="done", words=(names[0] if len(names) == 1 else ", ".join(names[:-1]) + " and " + names[-1]) + (" is" if len(names) == 1 else " are") + " in your app menu now", new=new, end=time.time())
        return tell("Installed", " and ".join(names[:3]) + ". Find it in the app menu", book()[new[0]].get("icon", ""))
    if not setup:
        with edit() as b:
            if k in b: b[k]["played"] = int(time.time())
    if code and took < 20 or setup and code:
        words, part = why(f, code, took); put(k, step="failed", words=words, part=part, end=time.time()); return tell(g["name"], words)
    put(k, step="done", words="It ended. Nothing new to put in the app menu" if setup else "Closed", end=time.time())
def split(t):
    try: return shlex.split(t.replace("\\", "\\\\"))
    except ValueError: return t.split()
def mates(k):
    """the programs of one start, without the servants of Wine"""
    out = []
    for d in Path("/proc").iterdir():
        if d.name.isdigit():
            with contextlib.suppress(OSError):
                if f"\0ARARYA_RUN={k}\0".encode() in b"\0" + (d / "environ").read_bytes() + b"\0" and (d / "comm").read_text().strip() not in SERVANTS: out.append(int(d.name))
    return out


# ---- macOS
def darling(*a): return ["darling", "shell", *a]
def there(p): return "/Volumes/SystemRoot" + str(p)
def mac_env(k): return os.environ | {"DPREFIX": str(room("mac")), "ARARYA_RUN": k}
def mac_apps(): return set(room("mac").glob("Applications/*.app"))
def work_mac(k, g, setup):
    if lacking("mac"): raise Bad("Darling is not installed yet")
    f = RUN / f"{k}.log"; ROOT.mkdir(parents=True, exist_ok=True); p = Path(g["exe"])
    with open(f, "ab") as log:
        if setup:
            put(k, step="install", words="Copying the app out of the disk image" if g["app"] else "Installing. The first time also sets up a small macOS"); new = []
            if g["app"]:
                at = ROOT / "apps" / k; part = at.with_name(k + ".part"); shutil.rmtree(part, ignore_errors=True); part.mkdir(parents=True)
                try:
                    top = peek.unpack(p, g["app"], part)
                    if not (top / "Contents/MacOS" / g["run"]).is_file(): raise ValueError
                    shutil.rmtree(at, ignore_errors=True); at.mkdir(); shutil.move(top, at / top.name)
                except (ValueError, OSError, subprocess.SubprocessError): raise Bad("The app could not be copied out of the disk image. Is the disk full, or the download broken?")
                finally: shutil.rmtree(part, ignore_errors=True)
                new = [(g["name"], at / top.name / "Contents/MacOS" / g["run"], g.get("icon", ""))]
            else:
                with tempfile.TemporaryDirectory(prefix="ararya-") as t:
                    if p.suffix.lower() == ".dmg": disk, _ = peek.inside(p, t); peek.seven("x", "-y", "-p-", f"-o{t}/out", str(disk), g["pkg"]); p = Path(t) / "out" / g["pkg"]
                    before = mac_apps(); code = ran(k, darling("installer", "-pkg", there(p), "-target", "/"), mac_env(k), log, HOME)
                if code: raise Bad("Darling could not install it")
                for a in mac_apps() - before:
                    with contextlib.suppress(Exception):
                        import plistlib; d = plistlib.loads((a / "Contents/Info.plist").read_bytes()); new.append((d.get("CFBundleName") or a.stem, a / "Contents/MacOS" / Path(d["CFBundleExecutable"]).name, ""))
            ids = []
            for name, exe, icon in new:
                x = k if g["app"] else slug(name)
                with edit() as b: b[x] = b.get(x, {}) | dict(name=str(name)[:80], kind="mac", exe=str(exe), folder=str(exe.parents[3]), layer="mac", icon=icon, installed=True, menu=True, added=int(time.time())); row = b[x]
                menu(x, row); ids.append(x)
            words = f"{new[0][0]} is in your app menu now" if len(new) == 1 else "Installed. Commands it brought work in: darling shell" if not new else f"{len(new)} apps are in your app menu now"
            put(k, step="done", words=words, new=ids, end=time.time()); return tell("Installed", words, g.get("icon", ""))
        if not room("mac").exists(): put(k, words="Setting up a small macOS. Only this once")
        t = time.time(); put(k, step="run", words="Running"); code = ran(k, darling(there(p)), mac_env(k), log, HOME); took = time.time() - t
    with edit() as b:
        if k in b: b[k]["played"] = int(time.time())
    if status(k).get("stopped") or not code: return put(k, step="done", words="Closed", end=time.time())
    said = f.read_text(errors="replace")[-200_000:]; m = re.search(r"Library not loaded: (\S+)", said)
    words = "Darling is not set up right: its launcher needs to belong to root. Install darling-bin again" if "setuid" in said else f"It needs {Path(m[1]).name}, a part of macOS that Darling does not have yet" if m else "It did not open. Darling can not run most apps with windows yet" if took < 30 else f"It stopped with an error ({code})"
    put(k, step="failed", words=words, part=None, end=time.time()); tell(g["name"], words)


# ---- Android
def phone(k, g, o):
    """the machine an app goes to, made when there is none"""
    import emu; droid = emu.droid(); name = o.get("machine") or g.get("machine", ""); have = {m["name"]: m for m in phones()}
    if name not in have: name = ""
    if not name and not o.get("fetch"): name = next((m for m, d in have.items() if d["api"] >= g.get("least", 1) and (g.get("api") != "30" or d["api"] == 30)), "")
    if not name:
        api = str(o.get("api") or g.get("api") or "34")
        if not o.get("accept"): raise Bad("Android is not here yet")
        def say(word="", got=0, total=0, **_):
            if status(k).get("stopped"): raise Bad("Stopped")
            put(k, step="fetch", words=word, part_done=got / total if total else -1, got=got, total=total)
        droid.tell = say; put(k, step="fetch", words="Asking Google")
        try: droid.get(api, "accept")
        except droid.Stop as e: raise Bad(str(e))
        name = "Android" if "Android" not in have and not (emu.ROOT / "Android").exists() else f"Android {droid.VERSIONS[api][0].split()[-1]}"
        try: droid.create(name, {"kind": "android", "api": api, "ram": 4, "cpus": 4, "disk": 32})
        except (droid.Stop, emu.Stop) as e: raise Bad(str(e))
    return name
def work_android(k, g, o):
    import emu; droid = emu.droid(); name = phone(k, g, o)
    try:
        if not droid.alive(name): put(k, step="prepare", words="Starting Android. The first time takes a minute or two"); droid.start(name)
        t = time.time()
        while not droid.row(name, emu.read(name))["booted"]:
            if not droid.alive(name): raise Bad("Android stopped while it was starting")
            if status(k).get("stopped"): return put(k, step="done", words="Stopped", end=time.time())
            if time.time() - t > 420: raise Bad("Android does not get ready. Look in Ararya Emulator")
            time.sleep(.5)
        if o.get("install"):
            put(k, step="install", words="Installing it on Android"); droid.handle("apk", name, g["exe"])
            with edit() as b: b[k] = b.get(k, {}) | {x: g[x] for x in ("name", "exe", "package", "icon", "least", "api")} | dict(kind="android", machine=name, installed=True, menu=True, added=int(time.time())); row = b[k]
            menu(k, row)
        put(k, step="run", words="Opening"); code, said = droid.call(name, "shell", "monkey", "-p", g["package"], "-c", "android.intent.category.LAUNCHER", "1", t=30)
        if code or "No activities found" in said: raise Bad("It is on Android, but it has nothing to open. Some apps only work in the background")
        with edit() as b: b[k]["played"] = int(time.time())
    except (droid.Stop, emu.Stop) as e: raise Bad(str(e))
    put(k, step="done", words=f"Open on {name}" + (", and in your app menu" if o.get("install") else ""), end=time.time())


# ---- orders
def begin(k, name, icon, layer, file, *a):
    if busy(status(k)): raise Bad("It is open already")
    RUN.mkdir(mode=0o700, parents=True, exist_ok=True); (RUN / f"{k}.json").unlink(missing_ok=True); (RUN / f"{k}.log").write_text("")
    put(k, id=k, name=name, icon=icon, layer=layer, file=file, step="prepare", words="One moment", time=time.time(), pid=os.getpid(), end=0); alone("work", k, *a)
    for _ in range(100):
        if status(k).get("pid") != os.getpid(): break
        time.sleep(.02)
    return {"done": True, "id": k}
def run(p, o):
    d = look(p); k = d["id"]
    if d["trouble"]: raise Bad(d["trouble"])
    if d["kind"] != "windows" and not on(d["kind"]): raise Bad(OFF(d["kind"]))
    if d["kind"] == "android": return begin(k, d["name"], d["icon"], "android", str(p), json.dumps({"g": {x: d[x] for x in ("name", "package", "icon", "least", "api")} | {"exe": str(p)}, "o": {x: o[x] for x in ("machine", "api", "accept", "fetch") if x in o} | {"install": True}}))
    if d["kind"] == "mac":
        return begin(k, d["name"], d["icon"], "mac", str(p), json.dumps({"g": {x: d[x] for x in ("name", "icon", "app", "run", "pkg")} | {"exe": str(p), "kind": "mac"}, "setup": True}))
    layer = o.get("layer") or book().get(k, {}).get("layer") or d["layer"]
    if layer not in ("wine", "proton"): raise Bad("Unknown layer")
    g = dict(name=d["name"], kind="windows", exe=str(p), layer=layer, icon=d["icon"]); setup = o.get("setup", d["setup"])
    if not on(layer): raise Bad(OFF(layer))
    if not setup:
        with edit() as b: b[k] = {"menu": False, "added": int(time.time())} | b.get(k, {}) | g; g = b[k]
    return begin(k, g["name"], g["icon"], layer, str(p), json.dumps({"g": g, "setup": setup}))
def start(k):
    g = book().get(k)
    if not g: raise Bad("Unknown program")
    if not on(way := g.get("layer") or g["kind"]): raise Bad(OFF(way))
    if g["kind"] == "android": return begin(k, g["name"], g.get("icon", ""), "android", g["exe"], json.dumps({"g": g, "o": {}}))
    if not Path(g["exe"]).is_file(): raise Bad("The program is gone. Was it moved or removed?")
    return begin(k, g["name"], g.get("icon", ""), g["layer"], g["exe"], json.dumps({"g": g}))
def work(k, d):
    put(k, pid=os.getpid()); g = d.get("g") or {"name": "Ararya Runner"}
    try: work_way(k, d["way"], d["o"]) if d.get("way") else work_android(k, g, d["o"]) if g.get("package") else remove_with(k, g, d["gone"]) if d.get("gone") else get_part(k, g, d["verb"], d.get("setup")) if d.get("verb") else (work_mac if g["kind"] == "mac" else work_windows)(k, g, d.get("setup", False))
    except (Bad, OSError, ValueError, KeyError, subprocess.SubprocessError) as e:
        if status(k).get("stopped"): return put(k, step="done", words="Stopped", part=None, end=time.time())
        words = str(e) if isinstance(e, Bad) else f"That did not work: {e}"; put(k, step="failed", words=words, part=None, end=time.time()); tell(g.get("name", "Ararya Runner"), words)
def opened(t):
    """a double click"""
    p = path(t); k = known(p)
    if k and book()[k]["kind"] == "windows" and on(book()[k]["layer"]): return start(k)
    if subprocess.run(["qs", "ipc", "call", "runner", "open", str(p)], capture_output=True, timeout=10).returncode: raise Bad("Ararya Shell is not running")
    return {"done": True}
def stop(k):
    put(k, stopped=True)
    for sig, wait in ((signal.SIGTERM, 2.5), (signal.SIGKILL, 0)):
        for pid in mates(k):
            if pid != os.getpid():
                with contextlib.suppress(OSError): os.kill(pid, sig)
        end = time.time() + wait
        while time.time() < end and mates(k): time.sleep(.1)
    if status(k).get("layer") == "mac" and shutil.which("darling") and not used("mac", k): subprocess.run(["darling", "shutdown"], env=mac_env(k), capture_output=True, timeout=20)
    return {"done": True}
def quit_all():
    """for when something hangs and shows no window any more"""
    n = 0
    for k, s in all_status().items():
        if busy(s) and s.get("layer") in ("wine", "proton"): stop(k); n += 1
    if room("wine").is_dir() and shutil.which("wineserver"): subprocess.run(["wineserver", "-k"], env=env("wine"), capture_output=True, timeout=20)
    return {"done": True, "closed": n}
def change(k, new):
    with edit() as b:
        if k not in b: raise Bad("Unknown program")
        for x, kind in (("name", str), ("menu", bool), ("layer", str), ("args", str)):
            if x in new:
                if not isinstance(new[x], kind) or x == "name" and not new[x].strip() or x == "layer" and (new[x] not in ("wine", "proton") or b[k].get("installed")): raise Bad("That cannot be set")
                if x == "layer" and not on(new[x]): raise Bad(OFF(new[x]))
                b[k][x] = new[x].strip()[:400] if kind is str else new[x]
        g = b[k]
    menu(k, g); return {"done": True}
def get_part(k, g, verb, setup):
    if not shutil.which("winetricks"): raise Bad("winetricks is not installed yet")
    name = next(n for _, v, n in PARTS if v == verb); layer = g["layer"]; put(k, step="fetch", words=f"Getting {name}", part_done=-1)
    with open(RUN / f"{k}.log", "ab") as log:
        ready(k, layer, log); code = ran(k, (["winetricks", "-q", verb] if layer == "wine" else ["umu-run", "winetricks", "-q", verb]), env(layer, k), log, HOME)
    if status(k).get("stopped"): return put(k, step="done", words="Stopped", end=time.time())
    if code: raise Bad(f"{name} could not be installed. Is the internet working?")
    (RUN / f"{k}.log").write_text(""); put(k, part=None); work_windows(k, g, setup)
def parts(k, verb):
    s = status(k); g = book().get(k) or {}
    if verb not in {v for _, v, _ in PARTS} or not s: raise Bad("Unknown part")
    if not shutil.which("winetricks"): return {"needs": ["winetricks"]}
    if not g:
        p = Path(s.get("file", "")); g = dict(name=s["name"], kind="windows", exe=str(p), layer=s["layer"], icon=s.get("icon", ""))
    return begin(k, g["name"], g.get("icon", ""), g["layer"], g["exe"], json.dumps({"g": g, "verb": verb, "setup": not book().get(k)}))
# ---- removing
def uninstaller(g):
    """the command Windows would use, from the registry"""
    at = room(g["layer"]); at = at if (at / "system.reg").exists() else at / "pfx"; exe = Path(g["exe"]); home = exe.parent
    for f in ("system.reg", "user.reg"):
        for m in re.finditer(r"^\[(Software\\\\(?:Wow6432Node\\\\)?Microsoft\\\\Windows\\\\CurrentVersion\\\\Uninstall\\\\[^\]]+)\][^\n]*\n(.*?)(?=^\[|\Z)", game.read(at / f), re.M | re.S | re.I):
            v = {a.lower(): re.sub(r"\\(.)", r"\1", b) for a, b in re.findall(r'^"(\w+)"=(?:str\(2\):)?"((?:[^"\\]|\\.)*)"', m[2], re.M)}; cmd = v.get("uninstallstring", "")
            if not cmd or v.get("systemcomponent"): continue
            its = [unix(g["layer"], x.split(",")[0]) for x in (v.get("installlocation", ""), v.get("displayicon", ""), (re.match(r'"?([^"]+?\.exe)', cmd, re.I) or ["", ""])[1]) if x]
            its = [x if x.is_dir() else x.parent for x in its if x]
            # the folder of the program, but never one as wide as Program Files
            if any((x == home or x in home.parents or home in x.parents) and len(x.relative_to(drive(g["layer"])).parts) > 1 for x in its if drive(g["layer"]) in x.parents) or v.get("displayname", "").lower().startswith(g["name"].lower()): return cmd
    return ""
def remove_with(k, g, cmd):
    layer = g["layer"]; put(k, step="remove", words="Follow the steps in its window"); m = re.match(r'\s*"([^"]+)"\s*(.*)|\s*(.+?\.exe)\s*(.*)', cmd, re.I); exe, args = ((m[1] or m[3]), (m[2] or m[4] or "")) if m else (cmd, "")
    if "msiexec" in exe.lower(): a = ["msiexec", *split(re.sub(r"(?i)/i\s*(?=\{)", "/x", args))]
    else:
        f = unix(layer, exe)
        if not f or not f.is_file(): raise Bad("Its uninstaller is gone")
        a = [str(f), *split(args)]
    with open(RUN / f"{k}.log", "ab") as log:
        ran(k, [*wine(layer), *a], env(layer, k), log, HOME)
        for _ in range(120):
            time.sleep(.5)
            if not mates(k): break
    if Path(g["exe"]).exists(): return put(k, step="done", words="It is still installed", end=time.time())
    sweep(k); put(k, step="done", words="Removed", end=time.time())
def sweep(k):
    """out of the list; so is everything else of it that went away with it"""
    with edit() as b:
        for x in [x for x, g in b.items() if x == k or g["kind"] == "windows" and g.get("installed") and b[k]["kind"] == "windows" and Path(g["exe"]).parent == Path(b[k]["exe"]).parent and not Path(g["exe"]).exists()]:
            g = b.pop(x); menu(x, None)
            if g.get("icon", "").startswith(str(PICS)): Path(g["icon"]).unlink(missing_ok=True)
def remove(k):
    g = book().get(k)
    if not g: raise Bad("Unknown program")
    if busy(status(k)): raise Bad("Close it first")
    if g["kind"] == "android":
        import emu; droid = emu.droid()
        if g["machine"] in {m["name"] for m in phones()}:
            if not droid.alive(g["machine"]): raise Bad(f"Start {g['machine']} in Ararya Emulator first, then it can be taken off")
            code, said = droid.call(g["machine"], "uninstall", g["package"], t=60)
            if code and "Unknown package" not in said and "DELETE_FAILED_INTERNAL_ERROR" not in said: raise Bad("Android did not remove it: " + said[-120:])
    elif g["kind"] == "mac":
        at = ROOT / "apps" / k; at = at if at.is_dir() else Path(g["exe"]).parents[2]
        if at.is_dir() and ROOT in at.parents and subprocess.run(["gio", "trash", str(at)], capture_output=True).returncode: raise Bad("It could not be put in the trash")
    elif g.get("installed") and Path(g["exe"]).exists() and (cmd := uninstaller(g)): return begin(k, g["name"], g.get("icon", ""), g["layer"], g["exe"], json.dumps({"g": g, "gone": cmd}))
    sweep(k); return {"done": True}
def fresh(layer):
    if layer not in ("wine", "proton", "mac"): raise Bad("Unknown layer")
    if used(layer): raise Bad("Close its programs first")
    at = room(layer)
    if layer == "wine" and shutil.which("wineserver"): subprocess.run(["wineserver", "-k"], env=env(layer), capture_output=True); time.sleep(.3)
    if layer == "mac" and shutil.which("darling"): subprocess.run(["darling", "shutdown"], env=mac_env(""), capture_output=True, timeout=20)
    if at.exists() and subprocess.run(["gio", "trash", str(at)], capture_output=True).returncode: raise Bad("It could not be put in the trash")
    with edit() as b:
        for k in [k for k, g in b.items() if g["kind"] != "android" and g.get("installed") and g["layer"] == layer and at in Path(g["exe"]).parents]: b.pop(k); menu(k, None)
    return {"done": True}
def small(on):
    f = ROOT / "small"; ROOT.mkdir(parents=True, exist_ok=True); f.unlink(missing_ok=True) if on else f.touch(); return {"done": True}
def default(on=False):
    if on:
        for t in TYPES: subprocess.run(["xdg-mime", "default", "ararya-runner.desktop", t], capture_output=True)
    return all(subprocess.run(["xdg-mime", "query", "default", t], capture_output=True, text=True).stdout.strip() == "ararya-runner.desktop" for t in (TYPES[0], TYPES[4], TYPES[5], TYPES[6]))
def preview(p, to):
    d = peek.windows(p) if KINDS[p.suffix.lower()] == "windows" else peek.android(p) if KINDS[p.suffix.lower()] == "android" else peek.mac(p)
    if d["icon"][:4] != b"\x89PNG": raise Bad("It has no picture")
    Path(to).write_bytes(d["icon"]); return {"done": True}


def main():
    what, *a = sys.argv[1:] or [""]
    if a and what in ("start", "stop", "remove", "set", "clear", "parts", "work") and not re.fullmatch(r"[a-z0-9-]{1,60}", a[0]): sys.exit("Which program?")
    if what == "work": return work(a[0], json.loads(a[1]))
    if what == "watch":
        with contextlib.suppress(BrokenPipeError, KeyboardInterrupt): watch()
        return
    acts = {"picture": lambda: preview(path(a[0]), a[1]), "open": lambda: opened(a[0]) if a else {"done": not subprocess.run(["qs", "ipc", "call", "runner", "toggle"], capture_output=True, timeout=10).returncode}, "look": lambda: look(path(a[0])), "list": listing, "run": lambda: run(path(a[0]), json.loads(a[1]) if a[1:] else {}), "start": lambda: start(a[0]), "stop": lambda: stop(a[0]), "remove": lambda: remove(a[0]), "set": lambda: change(a[0], json.loads(a[1])),
        "parts": lambda: parts(*a[:2]), "enable": lambda: enable(a[0], json.loads(a[1]) if a[1:] else {}), "disable": lambda: disable(a[0]), "direct": lambda: directx(a[0]), "quit": quit_all, "fresh": lambda: fresh(a[0]), "fit": lambda: small(a[0] == "on"), "default": lambda: {"default": default(a[:1] == ["on"])}, "clear": lambda: ((RUN / f"{a[0]}.json").unlink(missing_ok=True) if not busy(status(a[0])) else None, {"done": True})[1]}
    if what not in acts: sys.exit(__doc__)
    try: r = acts[what]()
    except (Bad, game.Bad, OSError, ValueError, LookupError, subprocess.SubprocessError) as e:
        r = {"error": str(e) if isinstance(e, (Bad, game.Bad)) else f"That did not work: {e}"}
        if what in ("open", "start") and not os.environ.get("ARARYA_WINDOW"): tell("Ararya Runner", r["error"])
    print(json.dumps(r)); sys.exit("error" in r)


if __name__ == "__main__": main()
