"""Reads the command line. One word is one function."""
import json, subprocess, sys
from . import anime, boost, builds, choices, consoles, faces, found, frames, hoyoplay, overview, perf, running, shelf, starting, wine
from .base import Bad

def main():
    what, *a = sys.argv[1:] or ["state"]
    try:
        r = {"state": overview.state, "save": lambda: choices.save(json.loads(a[0]), "restart" in a[1:]), "mind": lambda: boost.mind(a[0]), "frames": lambda: frames.choose(a[0]), "boost": lambda: boost.switch(a[0], a[1] == "on"), "look": lambda: wine.look(a[0], a[1] == "on"), "play": lambda: starting.play(a[0]), "add": lambda: shelf.add(*a[:2]), "forget": lambda: shelf.forget(a[0], "all" in a[1:]), "stop": lambda: running.stop(a[0]), "set": lambda: faces.change(a[0], json.loads(a[1])), "take": lambda: found.take(*a[:2]), "skip": lambda: found.skip(a[0], a[1]), "run": lambda: (consoles.run_sony if a[0][:3] == "ps:" else starting.run_own)(a[0]), "folder": lambda: consoles.folder(a[0]), "unfolder": lambda: consoles.folder(a[0], False), "tools": lambda: {"tools": builds.installed(True)}, "catalog": lambda: builds.catalog("fresh" in a),
             "get": lambda: builds.get(a[0], a[1]), "hoyoplay": hoyoplay.setup, "update": lambda: hoyoplay.update(a[0]), "anime": lambda: anime.mark(a[0], a[1] == "on"), "drop": lambda: builds.drop(a[0]), "perf": perf.perf, "mangohud": lambda: perf.mangohud(json.loads(a[0])), "gamemode": lambda: perf.gamemode(json.loads(a[0]))}[what]()
    except (Bad, OSError, ValueError, LookupError, subprocess.SubprocessError) as e:
        r = {"error": str(e) if isinstance(e, Bad) else f"That did not work: {e}"}
    print(json.dumps(r))
