"""Reads the command line. One word is one function."""
import contextlib, json, os, re, subprocess, sys
import game
from . import choices, clicked, listing, orders, parts, removing, status
from .base import Bad, path, RUN, tell

def main(doc):
    what, *a = sys.argv[1:] or [""]
    if a and what in ("start", "stop", "remove", "set", "clear", "parts", "work") and not re.fullmatch(r"[a-z0-9-]{1,60}", a[0]): sys.exit("Which program?")
    if what == "work": return orders.work(a[0], json.loads(a[1]))
    if what == "watch":
        with contextlib.suppress(BrokenPipeError, KeyboardInterrupt): status.watch()
        return
    acts = {"picture": lambda: clicked.preview(path(a[0]), a[1]), "open": lambda: orders.opened(a[0]) if a else {"done": not subprocess.run(["qs", "ipc", "call", "runner", "toggle"], capture_output=True, timeout=10).returncode}, "look": lambda: clicked.look(path(a[0])), "list": listing.listing, "run": lambda: orders.run(path(a[0]), json.loads(a[1]) if a[1:] else {}), "start": lambda: orders.start(a[0]), "stop": lambda: orders.stop(a[0]), "remove": lambda: removing.remove(a[0]), "set": lambda: orders.change(a[0], json.loads(a[1])),
        "parts": lambda: parts.parts(*a[:2]), "enable": lambda: choices.enable(a[0], json.loads(a[1]) if a[1:] else {}), "disable": lambda: choices.disable(a[0]), "direct": lambda: choices.directx(a[0]), "quit": orders.quit_all, "fresh": lambda: removing.fresh(a[0]), "fit": lambda: choices.small(a[0] == "on"), "default": lambda: {"default": choices.default(a[:1] == ["on"])}, "clear": lambda: ((RUN / f"{a[0]}.json").unlink(missing_ok=True) if not status.busy(status.status(a[0])) else None, {"done": True})[1]}
    if what not in acts: sys.exit(doc)
    try: r = acts[what]()
    except (Bad, game.Bad, OSError, ValueError, LookupError, subprocess.SubprocessError) as e:
        r = {"error": str(e) if isinstance(e, (Bad, game.Bad)) else f"That did not work: {e}"}
        if what in ("open", "start") and not os.environ.get("ARARYA_WINDOW"): tell("Ararya Runner", r["error"])
    print(json.dumps(r)); sys.exit("error" in r)
