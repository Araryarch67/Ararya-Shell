"""GameMode for every game that is played from here, unless you switched it off for one or for all. It is asked from outside, so nothing goes into the game and no shop has to change its settings."""
import contextlib, fcntl, json, re, shutil, subprocess, time
from pathlib import Path
from . import found, running, shelf
from .base import Bad, CACHE, CONF, run, write

OFF = CONF / "ararya/game-mode-off.json"          # {game: true}, and "all"
BIG = 200 << 20          # what uses this much memory is the game, not a helper of it
EVERY, WAIT, GONE = 5, 600, 15          # seconds: between two looks, for a game to appear (Steam may update it first), and until it counts as closed

def on(app, off=None):
    off = shelf.table(OFF) if off is None else off
    return not off.get("all") and not off.get(app)

def switch(app, yes):
    """counts at once, also for a game that runs"""
    from . import starting
    if app != "all" and not re.fullmatch(r"\d+|(own|heroic|lutris|ps):[\w:.-]+", app): raise Bad("Unknown game")
    with shelf.alone(OFF):
        t = shelf.table(OFF); t.pop(app, None)
        if not yes: t[app] = True
        write(OFF, json.dumps(t))
    if yes and app != "all" and on(app) and running.members(app): starting.mind(app)
    return {"done": True}

def memory(pid):
    with contextlib.suppress(OSError, ValueError, IndexError): return int(Path(f"/proc/{pid}/statm").read_text().split()[1]) * 4096
    return 0

def program(pid):
    """the Windows path it was started by"""
    with contextlib.suppress(OSError): return Path(f"/proc/{pid}/cmdline").read_text(errors="replace").split("\0")[0].replace("\\", "/").lower()
    return ""

def launcher(app):
    """the folder of the launcher that this one is, or that starts it. A launcher alone needs no speed, only what it opens"""
    g = shelf.book().get(app[4:]) if app[:4] == "own:" else None
    return Path(g["exe"]).parent.name.lower() if g and g["prefix"] in found.shops() else ""

def games(pids, house):
    if house:
        return {p for p in pids if (at := program(p)).endswith(".exe") and ":/windows/" not in at and memory(p) > BIG and (f"/{house}/" not in at or f"/{house}/games/" in at)}
    return {p for p in pids if memory(p) > BIG} or set(sorted(pids, key=memory)[-1:])

def ask(pid, yes=True):
    """only when it is not so yet: the same question switches it on and off"""
    with contextlib.suppress(OSError, ValueError, subprocess.SubprocessError):
        if bool(re.search(r"\] registered", run("gamemoded", f"-s{pid}", timeout=5).stdout)) != yes: run("gamemoded", f"-r{pid}", timeout=5)

def mind(app):
    """stays beside the game until it is closed"""
    g = shelf.book().get(app[4:]) if app[:4] == "own:" else None
    if not shutil.which("gamemoded") or g and shelf.installer(g): return {"done": True}
    CACHE.mkdir(parents=True, exist_ok=True)
    with open(CACHE / ("mind-" + re.sub(r"[^\w-]", "_", app)), "w") as l:
        try: fcntl.flock(l, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError: return {"done": True}          # one is there already
        house, known, seen, last = launcher(app), set(), False, time.time()
        while time.time() - last < (GONE if seen else WAIT):
            now = running.members(app)
            if now: seen, last = True, time.time()
            known &= now          # numbers are used again
            want = games(now, house) | known if on(app) else set()
            for p in want ^ known: ask(p, p in want)
            known = want
            time.sleep(EVERY)
    return {"done": True}
