#!/usr/bin/env python3
"""The servers that packages come from, for Ararya Shell Settings. Changes them only when another one is really faster.
  mirrors.py state         what is in use now (JSON)
  mirrors.py find          measures, one JSON line for each step. Changes nothing
  mirrors.py use ADDRESS   puts this one first; asks for the password with pkexec
  mirrors.py back          the servers from before the last change
The servers that were in use stay in the list behind the new one, so there is always another way."""
import json, os, subprocess, sys, time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from parts.mirrors import families, measure

LAST = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "ararya/mirrors.json"
def say(**k): print(json.dumps(k, ensure_ascii=False), flush=True)


def remembered():
    try: return json.loads(LAST.read_text())
    except (OSError, ValueError): return None


def state(f):
    if not f: return {"able": False, "note": families.why()}
    now = f.now()
    return {"able": bool(now), "note": "" if now else "Its list of servers could not be read", "now": now, "back": f.kept().exists(), "again": f.again(), "last": remembered()}


def find(f):
    now = f.now()
    if not now: raise families.Bad("The list of servers could not be read")
    say(step="Looking for servers near you")
    others = [u for u in measure.near(f.others(), 8) if measure.host(u) != measure.host(now[0])]
    if not others: raise families.Bad("No other servers answered. Is the internet on?")
    say(servers=[{"url": u, "host": measure.host(u), "now": u == now[0]} for u in (now[0], *others)])
    speed = {}
    for u in (now[0], *others):
        say(at=u); speed[u] = measure.speed(f.sample(u), 1_000_000, 1); say(url=u, speed=speed[u])
    # once more, longer and taking turns, so that a moment of bad luck does not decide
    best = [u for u in sorted(others, key=lambda u: -speed[u]) if speed[u] and f.fresh(u, now[0])][:2]; turns = {u: [] for u in (now[0], *best)}
    if best: say(step="Comparing the best ones with yours")
    for round_ in ((now[0], *best), (*best[::-1], now[0])) if best else ():
        for u in round_: say(at=u); turns[u].append(measure.speed(f.sample(u), 2_500_000, 2))
    for u, l in turns.items():
        if l: speed[u] = sum(l) / len(l); say(url=u, speed=speed[u])
    top = max(best, key=lambda u: speed[u], default=None); faster = bool(top) and speed[top] > speed[now[0]] * measure.MARGIN and all(a > b for a, b in zip(turns[top], turns[now[0]]))
    done = {"faster": faster, "best": top if faster else now[0], "host": measure.host(top if faster else now[0]), "speed": speed[top] if faster else speed[now[0]], "before": speed[now[0]], "beforeHost": measure.host(now[0]), "time": int(time.time())}
    LAST.parent.mkdir(parents=True, exist_ok=True); LAST.write_text(json.dumps(done)); say(done=done)


def as_root(*a):
    r = subprocess.run([*(os.environ.get("ARARYA_ROOT") or "pkexec").split(), sys.executable, "-I", str(Path(__file__).resolve()), *a], stdin=subprocess.DEVNULL, capture_output=True, text=True)
    if r.returncode in (126, 127): raise families.Bad("Nothing was changed")
    if r.returncode: raise families.Bad((r.stderr.strip().splitlines() or ["That did not work"])[-1])


def main():
    what, *a = sys.argv[1:] or ["state"]; f = families.here()
    try:
        if what == "state": return say(**state(f))
        if not f: raise families.Bad(families.why())
        if what == "find": find(f)
        elif what == "use" and len(a) == 1: families.good(a[0]); as_root("write", a[0]); say(ok=True, **state(f))
        elif what == "back": as_root("restore"); say(ok=True, **state(f))
        elif what == "write" and len(a) == 1: f.write(families.good(a[0]))
        elif what == "restore": f.restore()
        else: sys.exit(__doc__)
    except (families.Bad, OSError) as e:
        if what in ("write", "restore"): sys.exit(str(e))
        say(error=str(e)); sys.exit(1)


if __name__ == "__main__": main()
