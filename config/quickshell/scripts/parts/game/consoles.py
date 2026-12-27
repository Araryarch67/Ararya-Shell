"""PlayStation, through emulators. The games and the BIOS are yours."""
import contextlib, hashlib, json, os, re, shutil, subprocess, time, urllib.request
from pathlib import Path
from . import discs, running, shelf
from .base import Bad, CONF, HOME, read, write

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

def find_sony():
    out = {}
    def put(kind, path, name, **k):
        i = f"ps:{kind}:" + hashlib.sha256(str(k.get("title_id") or path).encode()).hexdigest()[:12]
        out.setdefault(i, {"kind": kind, "path": str(path), "name": name, **k})
    seen = 0
    for top in dict.fromkeys([str(HOME / "Games/PlayStation"), *discs.sony()["folders"]]):
        for at, dirs, files in os.walk(top):
            at = Path(at); seen += len(files)
            if seen > 20_000 or len(at.relative_to(top).parts) >= 5: dirs[:] = []
            if (at / "PS3_GAME/PARAM.SFO").exists():
                t = discs.sfo(at / "PS3_GAME/PARAM.SFO"); put("ps3", at, t.get("TITLE") or discs.tidy(at.name), icon=str(at / "PS3_GAME/ICON0.PNG")); dirs[:] = []; continue
            if (at / "eboot.bin").exists() and (at / "sce_sys/param.sfo").exists():
                t = discs.sfo(at / "sce_sys/param.sfo"); put("ps4", at, t.get("TITLE") or discs.tidy(at.name), icon=str(at / "sce_sys/icon0.png")); dirs[:] = []; continue
            dirs[:] = sorted(d for d in dirs if d[:1] != ".")
            mine = [at / f for f in sorted(files) if f[:1] != "." and os.path.splitext(f)[1].lower() in discs.DISCS]
            part = set()                    # files another file already stands for
            for f in mine:
                if f.suffix.lower() in (".cue", ".m3u"):
                    t = (read(f) or "")[:20_000]
                    part |= {(at / n.strip()).name.lower() for n in (re.findall(r'FILE\s+"?(.+?)"?\s+BINARY', t) if f.suffix.lower() == ".cue" else t.splitlines()) if n.strip()}
            for f in mine:
                if f.name.lower() in part: continue
                if kind := discs.which_disc(f):
                    pic = next((str(p) for e in (".jpg", ".png", ".webp") for p in (f.with_suffix(e), DATA / "duckstation/covers" / (f.stem + e), CONF / "PCSX2/covers" / (f.stem + e)) if p.exists()), "")
                    put(kind, f, discs.tidy(f.stem), cover=pic)
    for f in (RPCS3 / "dev_hdd0/game").glob("*/PARAM.SFO"):
        t = discs.sfo(f)
        if t.get("CATEGORY") in ("HG", "DG") and (f.parent / "USRDIR/EBOOT.BIN").exists() and re.fullmatch(r"\w{4,12}", f.parent.name): put("ps3", f.parent, t.get("TITLE") or f.parent.name, title_id=f.parent.name, icon=str(f.parent / "ICON0.PNG"))
    m = re.search(r"^pref-path:\s*(\S.*)$", read(CONF / "Vita3K/config.yml") or "", re.M)
    for at in dict.fromkeys([Path(m[1].strip().strip("\"'")).expanduser()] if m else [DATA / "Vita3K/Vita3K", DATA / "Vita3K"]):
        for f in at.glob("ux0/app/*/sce_sys/param.sfo"):
            i = f.parent.parent.name
            if re.fullmatch(r"\w{4,12}", i): put("vita", f.parent.parent, discs.sfo(f).get("TITLE") or i, title_id=i, icon=str(f.parent / "icon0.png"))
    return out

def emulator(kind):
    return next((p for b in CONSOLES[kind]["bin"] if (p := shutil.which(b))), "")

def sony_games():
    active = set(); past = discs.sony()["played"]
    for d in running.processes():
        with contextlib.suppress(OSError):
            if m := re.search(r"game\.py\0run\0(ps:\w+:\w+)\0", (d / "cmdline").read_text(errors="replace")): active.add(m[1])
    out = {}
    for i, g in find_sony().items():
        p = past.get(i, {}); icon = g.get("icon", ""); icon = icon if icon and os.path.exists(icon) else ""
        out[i] = shelf.blank(id=i, name=g["name"], folder=g["path"] if os.path.isdir(g["path"]) else os.path.dirname(g["path"]), size=os.path.getsize(g["path"]) if os.path.isfile(g["path"]) else 0, cover=g.get("cover", ""), hero=icon, played=p.get("played", 0), minutes=p.get("seconds", 0) // 60, running=i in active,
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
    with shelf.alone(SONY):
        t = discs.sony(); t["folders"] = [f for f in t["folders"] if f != str(p)] + ([str(p)] if add_ else []); write(SONY, json.dumps(t, indent=1))
    return {"done": True}

def run_sony(app):
    g = find_sony().get(app)
    if not g: raise Bad("The game is gone. Was it moved?")
    exe = emulator(g["kind"]); began = time.time()
    if not exe: raise Bad(f"{CONSOLES[g['kind']]['emulator']} is missing, see Shops")
    try: subprocess.run([exe, *CONSOLES[g["kind"]]["args"](g)])
    finally:
        with shelf.alone(SONY):
            t = discs.sony(); p = t["played"].get(app, {}); t["played"][app] = {"played": int(time.time()), "seconds": p.get("seconds", 0) + int(time.time() - began)}; write(SONY, json.dumps(t, indent=1))
    return {"done": True}
