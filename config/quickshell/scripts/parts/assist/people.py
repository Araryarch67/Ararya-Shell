"""Accounts: who is signed in, how much is left, signing in and out."""
import subprocess, sys, threading, time
import harness
from . import live, window
from .base import HERE, RUN, STATE

def who(e=None): e = e or live.engine; return live.using.get(e, "")
def known(e, i): return i == "" or any(a["id"] == i for a in live.accounts.get(e, []))
def name_of(e, i): return next((a["name"] for a in live.accounts.get(e, []) if a["id"] == i), "Main")

def state():
    a = harness.AGENTS.get(live.engine)
    def those(e): return [{"id": x["id"], "name": x["name"], "on": who(e) == x["id"], "checking": f"{e}/{x['id']}" in live.asking, **live.infos.get(f"{e}/{x['id']}", {})} for x in [{"id": "", "name": "Main"}, *live.accounts.get(e, [])]]
    window.out(state={"key": bool(live.key) if not a else bool(a.path()), "style": {"length": live.style.get("length", ""), "note": live.style.get("note", "")}, "engine": live.engine, "to": a.to if a else "Google", "model": live.picks.get(live.engine, "") if a else live.model, "models": live.lists.get(f"{live.engine}/{who()}", a.models) if a else live.models,
        "engines": [{"id": "gemini", "name": "Google Gemini", "have": True, "site": "", "limits": "Google shows the limits of a key in AI Studio.", "accounts": those("gemini")}]
            + [{"id": x.id, "name": x.name, "have": bool(x.path()), "site": x.site, "limits": x.limits, "accounts": those(x.id)} for x in harness.AGENTS.values()]})

def room():
    d = STATE / "assistant"; d.mkdir(parents=True, exist_ok=True); return d          # an empty folder of its own

def check(e, i, old=120):
    """Who is signed in and how much is left, asked of the agent itself."""
    a, n = harness.AGENTS.get(e), f"{e}/{i}"
    if not a or not a.path() or n in live.asking or time.time() - live.infos.get(n, {}).get("at", 0) < old: return
    live.asking.add(n); state()
    try: got = a.look(a.env(i), room())
    except Exception as x: got = {}; print(repr(x), file=sys.stderr)
    live.infos[n] = {**got, "at": time.time()}; live.asking.discard(n); state()

def later(f, *a): threading.Thread(target=f, args=a, daemon=True).start()

def learn():
    a, i = harness.AGENTS.get(live.engine), who(); n = f"{live.engine}/{i}"
    if a and a.path():
        if n not in live.lists: live.lists[n] = a.list(a.env(i)); state()
        check(a.id, i)

def signed_in(e, i, end):
    """Waits until the sign-in in the terminal has ended."""
    for _ in range(3600):
        if end.exists(): end.unlink(missing_ok=True); live.lists.pop(f"{e}/{i}", None); check(e, i, 0); learn(); return
        time.sleep(0.5)

def browser(e, i, a):
    """The agent opens its own page in the browser and waits for it. Only whether it worked is looked at here."""
    n = f"{e}/{i}"; p = live.signs[n] = subprocess.Popen(a.signing(i), env=a.env(i), cwd=room(), stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True); window.out(signing=[e, i])
    try: p.wait(600)
    except subprocess.TimeoutExpired: p.terminate(); p.wait()
    mine = live.signs.get(n) is p
    if mine: del live.signs[n]; window.out(signing=None)
    live.lists.pop(n, None); live.infos.pop(n, None); check(e, i, 0); learn()
    if mine and not live.infos.get(n, {}).get("in"): window.out(unsigned=a.name + " is not signed in yet. Try again, or do it in a terminal.")

def unsign(n):
    p = live.signs.pop(n, None)
    if p and p.poll() is None: p.terminate()
    window.out(signing=None)

def sign_in(e, i, way=""):
    a = harness.AGENTS[e]
    if not a.path(): return
    unsign(f"{e}/{i}")
    if a.quiet and not way: later(browser, e, i, a); return
    RUN.mkdir(mode=0o700, exist_ok=True); end = RUN / f"login-{e}-{i or 'main'}.end"; end.unlink(missing_ok=True)
    window.out(open=["python3", "-I", str(HERE / "assist.py"), "login", e, i, *([way] if way else [])]); later(signed_in, e, i, end)
