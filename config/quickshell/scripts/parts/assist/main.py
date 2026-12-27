"""Reads the command line, and what the window says."""
import json, os, re, sys, time
import harness
from . import agents, gemini, history, keys, live, machine, mcp, people, private, terminal, window
from .base import MOST, STATE, text
from .inbox import HEARS, accounts, chats, choices, questions      # reading them fills HEARS


def remember():
    """Goes on where it was, and tells the window."""
    try:
        d = json.loads(text(STATE / "assistant.json", 20_000_000)); live.model = d.get("model", ""); live.engine = d.get("engine", "gemini"); live.picks = d.get("picks", {}); live.engine = live.engine if live.engine in harness.AGENTS else "gemini"
        live.accounts, live.using = d.get("accounts", {}), d.get("using", {}); live.using = {e: i for e, i in live.using.items() if people.known(e, i)}
        live.style = d.get("style") if isinstance(d.get("style"), dict) else {}
        live.chats = [c for c in d.get("chats", []) if (history.CHATS / (c["id"] + ".json")).exists()]
        if "chats" not in d and d.get("view"): live.view, live.talk = d["view"], d["talk"]; history.keep(); live.view, live.talk, live.chat = [], [], ""          # from before there was a list
        if time.time() - d.get("time", 0) < 86400 and (d.get("chat") or live.chats): history.open_chat(d.get("chat") or live.chats[0]["id"])
    except (ValueError, KeyError, AttributeError, TypeError): pass
    live.key = keys.load_key()
    if not live.key and live.engine == "gemini" and not (STATE / "assistant.json").exists(): live.engine = next((x.id for x in harness.AGENTS.values() if x.path()), live.engine)          # the first time: what you have already
    window.out(view=live.view); people.state(); history.tell_chats()
    if live.key: people.later(gemini.fresh)
    people.later(people.learn)

def window_open():
    terminal.sweep(); remember()
    for l in sys.stdin:
        try: m = json.loads(l)
        except ValueError: continue
        w = next((w for w in m if w in HEARS), None)
        if w: HEARS[w](m)

def start(doc):
    os.umask(0o077)
    if sys.argv[1:2] == ["run"] and len(sys.argv) == 4 and re.fullmatch(r"[\w-]+", sys.argv[2]): terminal.run(sys.argv[2], sys.argv[3])
    elif sys.argv[1:2] == ["login"] and len(sys.argv) in (4, 5) and sys.argv[2] in harness.AGENTS and re.fullmatch(r"[0-9a-f]*", sys.argv[3]): terminal.login(*sys.argv[2:])
    elif sys.argv[1:2] == ["mcp"]: mcp.mcp(*sys.argv[2:3])
    elif sys.argv[1:] == ["show"]:
        for a in machine.AREAS: print(f"\n######## {a}\n" + private.hide(machine.look(a))[:MOST])
        for l in ("shell", "hyprland", "system", "user", "kernel", "previous_start", "crashes", "packages"): print(f"\n######## log: {l}\n" + private.hide(machine.logs(l))[:MOST])
        print("\n######## check-up\n" + private.hide(machine.check_up()))
    elif len(sys.argv) == 1:
        try: window_open()
        finally: agents.end_child()
    else: sys.exit(doc)
