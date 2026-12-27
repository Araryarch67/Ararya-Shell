"""Questions, files, and what came of a button."""
import re, socket
import apps
from .. import agents, answering, history, live, people, private, window
from ..base import RUN, text
from . import on


@on("ask")
def asked(m):
    answering.ask(m["ask"], files=[f for f in m.get("files", []) if isinstance(f, dict)][:6])

@on("again", "edit")
def once_more(m):
    """The last question once more, or {edit: [which question, new words]}"""
    mine = [i for i, v in enumerate(live.view) if "me" in v]; n, q = m["edit"] if "edit" in m else (len(mine) - 1, None)
    if live.busy or not isinstance(n, int) or not 0 <= n < len(mine): return
    old = live.view[mine[n]]; steps = [v for v in live.view[mine[n] + 1:] if str(v.get("step", "")).startswith(("Attached ", "The output of the command"))]
    history.cut(mine[n]); window.out(view=live.view)
    if q is None or old.get("with"): answering.ask(q or old["me"], old.get("more", ""), steps=steps)
    else: answering.ask(q)

@on("attach")
def given(m):
    answering.attach(str(m["attach"]))

@on("stop")
def stop(m):
    if not (m.get("stop")): return
    stop.set(); agents.end_child()
    try: live.answer.fp.raw._sock.shutdown(socket.SHUT_RDWR)
    except Exception: pass

@on("started")
def started(m):
    people.later(answering.ran, m["started"], "")

@on("result")
def result(m):
    i = m["result"]
    if re.fullmatch(r"[\w-]+", i):
        r = private.hide(text(RUN / (i + ".log"), 20_000)).strip()[-6000:]; code = text(RUN / (i + ".end")).strip()
        answering.ask("I ran it. This is what it said.", f"\nIt ended with code {code or 'unknown'}.\nOutput:\n{r or '(nothing)'}", steps=[{"step": "The output of the command", "sent": r or "(nothing)"}])

@on("act")
def act(m):
    """A button of act was pressed"""
    if not (isinstance(m.get("act"), list)): return
    def acting(i, title, what):
        try: good, said = apps.do(*what, wait=900)
        except (apps.No, TypeError) as e: good, said = False, str(e)
        window.out(ran=i, code=0 if good else 1, acted=title, said=said)
    people.later(acting, str(m.get("id", "")), str(m.get("title", "")), [str(x) for x in m["act"]][:3])

@on("acted")
def acted(m):
    answering.ask(f"I pressed \"{m['acted']}\". " + ("It worked." if m.get("ok") else "It failed.") + " Go on, or tell me briefly.", "\nWhat it said: " + private.hide(str(m.get("said", "")))[:1500])

@on("repaired")
def repaired(m):
    answering.ask(f"I pressed the button \"{m['repaired']}\". " + ("It worked. Check whether the problem is gone." if m.get("ok") else "It failed."))
