"""Reads the command line of Ararya Dev and hands it to commands/."""
import contextlib, json, subprocess, sys
from . import overview, setup
from .base import PROCS, Stop
from .commands import WORDS, data, logs, mail, php, power, sites      # reading them fills WORDS


def main(doc):
    a = sys.argv[1:]; w = a[0] if a else ""; x = (a[1:] + ["", "", "", ""])[:4]
    if w == "": return sheet()
    if w in ("help", "-h", "--help"): return print(doc)
    if w == "state": return print(json.dumps(overview.state()))
    if w not in WORDS: raise Stop(f"There is no command {w}. See: ararya dev help")
    if WORDS[w](w, a, x) is True: print(json.dumps({"done": True}) if not sys.stdout.isatty() else "Done.")

def sheet():
    s = overview.state()
    if s["need"]: print("Missing: " + ", ".join(s["need"]) + ". Set it up: ararya dev setup")
    print("Web server: " + ("on" if s["on"] else "off") + f", PHP {s['php'] or 'missing'}")
    for x in s["sites"]: print(f"  {'-' if x['off'] else '*'} {x['name']:<24} {x['url']:<44} {'' if not x['dir'] or x['kind'] == 'Static' else 'PHP ' + x['php']}  {', '.join(PROCS[r] for r in x['running'])}")
    if not s["sites"]: print("  No sites yet. Make one: ararya dev new blog")
    print("Services: " + (", ".join(f"{x['name']} on {x['port']}" for x in s["services"] if x["on"]) or "none"))


def in_terminal(w):
    """What asks for the password, so it needs a terminal."""
    end = "Done."
    try: setup.setup(sys.argv[2] if len(sys.argv) > 2 else "") if w == "setup" else setup.off() if w == "off" else setup.trust(w == "trust")
    except Stop as e: end = str(e)
    except KeyboardInterrupt: end = "Stopped."
    print("\n" + end)
    if "--wait" in sys.argv and sys.stdin.isatty():
        with contextlib.suppress(EOFError, KeyboardInterrupt): input("Press Enter to close this window.")
    sys.exit(end != "Done.")


def start(doc):
    w = sys.argv[1] if len(sys.argv) > 1 else ""
    if w in ("setup", "trust", "untrust", "off"): in_terminal(w)
    try: main(doc)
    except (Stop, OSError, ValueError, subprocess.CalledProcessError) as e:
        print(str(e) if sys.stdout.isatty() else json.dumps({"error": str(e)})); sys.exit(1)
    except KeyboardInterrupt: sys.exit(130)
