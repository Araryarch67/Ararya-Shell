"""Answers from a coding agent you have (harness.py knows each one)."""
import json, os, re, signal, subprocess, sys, threading, time
import harness
from . import answering, gemini, history, live, people, private, rulebook, toolbox, window
from .base import HERE, RUN

def earlier():
    """What was said before with someone else, for an agent that joins now."""
    said = [w for v, t in history.pairs() for w in ("Person: " + v["me"] + v.get("more", ""), "Assistant: " + t)]
    asked = [v for v in live.view[:-1] if "me" in v]          # the last one, if nobody could answer it
    if asked and not any(v is asked[-1] for v, _ in history.pairs()): said.append("Person: " + asked[-1]["me"] + asked[-1].get("more", "") + "\n(No answer came.)")
    return "This was said before:\n" + private.hide("\n\n".join(said))[-6000:] + "\n\nNow the person says:\n" if said else ""

def agent_turn(a, question, session):
    """One question for a coding agent. Returns (what it said, what went wrong, its conversation)."""
    RUN.mkdir(mode=0o700, exist_ok=True); home = a.env(people.who())
    events = RUN / f"turn-{os.getpid()}-{time.time_ns()}.jsonl"; events.touch()
    how = rulebook.rules() + f"\n- You have only the tools of the server ararya. There is no shell and there are no files.\nToday is {time.strftime('%A, %d %B %Y, %H:%M')}."
    cmd, env, feed = a.command(how, [sys.executable, "-I", str(HERE / "assist.py"), "mcp", str(events)], question if session else earlier() + question, session, live.picks.get(a.id, ""), people.room(), home)
    env = {**home, "NO_COLOR": "1", **env}
    err = open(RUN / "agent.log", "w+")
    try: p = live.child = subprocess.Popen(cmd, cwd=people.room(), env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=err, text=True, errors="replace", start_new_session=True)
    except OSError as e: raise gemini.Oops(f"{a.name} could not be started: {e.strerror}")
    try: p.stdin.write(feed); p.stdin.close()
    except OSError: pass
    over = threading.Event()
    def watch():
        with events.open() as f:
            while True:
                last = over.is_set()
                for l in f:
                    e = json.loads(l)
                    if "doing" not in e: live.view.append(e)
                    window.out(**e)
                if last: return
                time.sleep(0.1)
    w = threading.Thread(target=watch, daemon=True); w.start()
    said, wrong, part = "", "", False
    for l in p.stdout:
        if live.stop.is_set(): break
        try: d = json.loads(l)
        except ValueError: continue
        if not isinstance(d, dict): continue
        for kind, v in a.read(d):
            if kind == "session": session = v
            elif kind == "part": part = True
            elif kind == "used": live.spent = [live.spent[0] + v["in"], live.spent[1] + v["out"]]
            elif kind == "limit": live.infos.pop(f"{a.id}/{people.who()}", None)
            elif kind == "error": wrong = str(v)
            elif kind == "tool" and not re.fullmatch(r"(?:mcp_+)?ararya_+(?:" + "|".join(toolbox.TOOLS) + ")", str(v)):        # its own tools are off; if one is there all the same, that is the end
                end_child(); raise gemini.Oops(f"{a.name} tried to use a tool of its own ({v}). It was stopped.")
            elif kind == "text" and v:
                if part and said and not said.endswith("\n"): v = "\n\n" + v
                part = False; said += v
                if not live.view or "text" not in live.view[-1]: live.view.append({"text": ""}); v = v.lstrip("\n")
                live.view[-1]["text"] += v; window.out(text=v)
    if live.stop.is_set(): end_child()
    code = p.wait(); over.set(); w.join(3); events.unlink(missing_ok=True); live.child = None
    if not said and not wrong and not live.stop.is_set():
        err.seek(0); wrong = "\n".join(private.ANSI.sub("", err.read()).strip().splitlines()[-3:]) or f"{a.name} ended with code {code} and gave no answer."
    err.close()
    return said, wrong, session

def end_child():
    if live.child and live.child.poll() is None:
        try: os.killpg(live.child.pid, signal.SIGTERM)
        except OSError: pass

def agent_work(question):
    a = harness.AGENTS[live.engine]; mine = f"{a.id}/{people.who()}"; live.spent, live.since = [0, 0], time.time()          # a conversation there belongs to one account
    try:
        had = live.sessions.get(mine, ""); said, wrong, session = agent_turn(a, question, had)
        if "reporting readiness" in wrong and not said and not live.stop.is_set(): said, wrong, session = agent_turn(a, question, had)        # slow at its first start
        if wrong and not said and had and not live.stop.is_set() and not harness.SIGN_IN.search(wrong) and not harness.LIMIT.search(wrong): said, wrong, session = agent_turn(a, question, "")       # its old conversation is gone
        if wrong and not live.stop.is_set(): answering.fail(f"{a.name}: " + private.hide(wrong)[:400], "limit" if harness.LIMIT.search(wrong) else "login" if harness.SIGN_IN.search(wrong) else "")
        if said or live.stop.is_set(): live.sessions = {mine: session} if session else {}
        # so that the other one knows it too, if you go on with that
        if said: live.talk.extend([{"role": "user", "parts": [{"text": question}]}, {"role": "model", "parts": [{"text": said}]}])
    except gemini.Oops as e: answering.fail(str(e), e.act)
    except Exception as e: answering.fail(f"{a.name} stopped unexpectedly."); print(repr(e), file=sys.stderr)
    if live.view and "text" in live.view[-1]: answering.note(live.picks.get(a.id, ""))
    live.busy = False; history.keep(); history.tell_chats(); window.out(done=True); people.later(people.check, a.id, people.who(), 60)
