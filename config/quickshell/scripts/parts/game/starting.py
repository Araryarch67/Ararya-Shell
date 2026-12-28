"""Starting a game, and what its options mean."""
import contextlib, os, re, shlex, shutil, subprocess, sys, time
from pathlib import Path
from . import anime, builds, consoles, found, frames, library, shelf, wine
from .base import Bad, run, SELF

def family(pid, tree):
    out = [pid]
    for x in tree.get(pid, []): out += family(x, tree)
    return out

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
    g = shelf.book().get(app[4:]) if app[:4] == "own:" else None
    if not g: raise Bad("Unknown game")
    if not shutil.which("umu-run"): raise Bad("umu-launcher is missing, see Tools")
    want = anime.tool(app[4:], g); tool = next((t["path"] for t in builds.installed() if t["name"] == want), "")
    if want and not tool: note(g["name"], f"{want} is gone, so it starts with the newest one there is")
    if not Path(g["exe"]).is_file(): raise Bad("The program is gone. Was it moved?")
    prefix = Path(g["prefix"]); prefix.mkdir(parents=True, exist_ok=True)
    if shutil.disk_usage(prefix).free < 2_000_000_000 and not (prefix / "user.reg").exists(): note(g["name"], "The disk is almost full. Its Windows needs about 1 GB"); raise Bad("The disk is almost full")
    more, lead, args = split_options(g.get("options", "")); args = [*shlex.split(g.get("args", "")), *args]
    e = {**os.environ, "WINEPREFIX": str(prefix), "GAMEID": "umu-default", **({"PROTONPATH": tool} if tool else {}), **frames.env(frames.limit()), **more}
    if not (prefix / "user.reg").exists(): subprocess.run(["umu-run", ""], env=e, timeout=900)
    with contextlib.suppress(Bad): wine.dress(prefix / "user.reg", g.get("look", True), round(library.scale() * 96))
    if g["prefix"] in found.shops(): wine.no_tray(prefix / "user.reg")
    exe = ["msiexec", "/i", g["exe"]] if g["exe"].lower().endswith(".msi") else [g["exe"]]
    began = time.time(); code = 0
    try: code = subprocess.run([*lead, "umu-run", *exe, *args], env=e, cwd=Path(g["exe"]).parent).returncode
    except FileNotFoundError as x: note(g["name"], f"{x.filename} is not installed. Take it out of the launch options, or install it under Tools"); raise Bad(f"{x.filename} is not installed")
    finally:
        with shelf.edit() as b:
            if app[4:] in b: b[app[4:]].update(played=int(time.time()), seconds=b[app[4:]].get("seconds", 0) + int(time.time() - began))
    if code > 0 and time.time() - began < 20: note(g["name"], "It closed right away. Try another Proton for it in Ararya Game, or take out its launch options")
    return {"done": True}

def start(*a):
    if run("systemd-run", "--user", "--collect", "--quiet", *a).returncode:
        subprocess.Popen(a, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)

def play(app):
    with contextlib.suppress(OSError, Bad, ValueError): frames.put()
    r = open_(app)
    mind(app); return r

def mind(app):
    """the one that asks for GameMode while it runs"""
    if shutil.which("gamemoded"): start(sys.executable, "-I", str(SELF), "mind", app)

def open_(app):
    if app.isdigit(): start("steam", f"steam://rungameid/{app}")
    elif app[:4] == "own:" and app[4:] in shelf.book():
        if not Path(shelf.book()[app[4:]]["exe"]).exists(): raise Bad("The program is gone. Was it moved?")
        if not shutil.which("umu-run"): raise Bad("umu-launcher is missing, see Tools")
        anime.tool(app[4:], shelf.book()[app[4:]])
        start(sys.executable, "-I", str(SELF), "run", app)
    elif m := re.fullmatch(r"heroic:([a-z]+):([\w.-]+)", app): start("xdg-open", f"heroic://launch?appName={m[2]}&runner={m[1]}")
    elif app[:3] == "ps:" and (g := consoles.find_sony().get(app)):
        c = consoles.CONSOLES[g["kind"]]
        if not consoles.emulator(g["kind"]): raise Bad(f"{c['emulator']} is missing, see Shops")
        start(sys.executable, "-I", str(SELF), "run", app)
    elif m := re.fullmatch(r"lutris:(\d+)", app): start("lutris", f"lutris:rungameid/{m[1]}")
    else: raise Bad("Unknown game")
    return {"done": True}
