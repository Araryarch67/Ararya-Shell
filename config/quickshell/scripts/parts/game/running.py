"""Which games run, and closing one that hangs."""
import contextlib, os, re, signal, time
from pathlib import Path
from . import heroic, shelf, starting
from .base import Bad, HOME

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

def ours():
    """games of our own that were started from here"""
    out = set()
    for d in processes():
        with contextlib.suppress(OSError):
            if m := re.search(r"game\.py\0run\0(own:[a-z0-9-]+)\0", (d / "cmdline").read_text(errors="replace")): out.add(m[1])
    return out

def members(app):
    """every process of one game, without the one of ours that counts its time"""
    tree, roots, out = {}, set(), set(); homes = set()
    if app[:4] == "own:" and (g := shelf.book().get(app[4:])): homes = {os.path.realpath(p) for p in (g["prefix"], g["prefix"] + "/pfx")}
    elif app[:7] == "heroic:" and (g := heroic.heroic_games(set(), 96).get(app)) and g["prefix"]: homes = {os.path.realpath(g["prefix"]), os.path.realpath(os.path.dirname(g["prefix"]) if g["prefix"].endswith("/pfx") else g["prefix"])}
    for d in processes():
        with contextlib.suppress(OSError, ValueError, IndexError):
            pid = int(d.name); tree.setdefault(int((d / "stat").read_text().rsplit(")", 1)[1].split()[1]), []).append(pid)
            line = (d / "cmdline").read_text(errors="replace")
            if app.isdigit() and (d / "comm").read_text().strip() == "reaper" and f"\0AppId={app}\0" in line: roots.add(pid)
            elif not app.isdigit() and f"game.py\0run\0{app}\0" in line: roots |= {pid}
            elif app[:7] == "lutris:" and "LUTRIS_GAME_UUID" in env(d): out.add(pid)
            elif homes and (p := env(d).get("WINEPREFIX")) and os.path.realpath(p) in homes: out.add(pid)
    for r in roots: out |= set(starting.family(r, tree))
    # the one that counts the time and Steam's own watcher end by themselves when the game is gone
    return out - roots - {os.getpid(), os.getppid()}

def stop(app):
    """ends a game that hangs: first asked, then by force. Only what belongs to this one game"""
    def mine(): return members(app)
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
