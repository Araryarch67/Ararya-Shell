"""Runs a Windows program, and says why it ended."""
import contextlib, re, shlex, subprocess, time
from pathlib import Path
from . import links, menu, shelf, status, wine
from .base import Bad, HOME, lacking, PARTS, RUN, SERVANTS, tell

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
        wine.ready(k, layer, log); before, exes = links.links(layer), links.programs(layer) if setup else {}
        exe = Path(g["exe"]); cmd = [*wine.wine(layer), *(["msiexec", "/i"] if exe.suffix.lower() == ".msi" else []), str(exe), *split(g.get("args", ""))]
        status.put(k, step="install" if setup else "run", words="Follow the steps in its window" if setup else "Running"); t = time.time()
        code = ran(k, cmd, wine.env(layer, k), log, g.get("folder") or exe.parent); took = time.time() - t
        if setup:
            status.put(k, step="install", words="Looking what is new")
            for _ in range(60):                     # many installers hand over to a second program
                time.sleep(.5)
                if not mates(k): break
                status.put(k, words="Follow the steps in its window")
            new = menu.adopt(layer, before, exes)
    if status.status(k).get("stopped"): return status.put(k, step="done", words="Closed", end=time.time())
    if setup and new:
        names = [shelf.book()[x]["name"] for x in new]; status.put(k, step="done", words=(names[0] if len(names) == 1 else ", ".join(names[:-1]) + " and " + names[-1]) + (" is" if len(names) == 1 else " are") + " in your app menu now", new=new, end=time.time())
        return tell("Installed", " and ".join(names[:3]) + ". Find it in the app menu", shelf.book()[new[0]].get("icon", ""))
    if not setup:
        with shelf.edit() as b:
            if k in b: b[k]["played"] = int(time.time())
    if code and took < 20 or setup and code:
        words, part = why(f, code, took); status.put(k, step="failed", words=words, part=part, end=time.time()); return tell(g["name"], words)
    status.put(k, step="done", words="It ended. Nothing new to put in the app menu" if setup else "Closed", end=time.time())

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
