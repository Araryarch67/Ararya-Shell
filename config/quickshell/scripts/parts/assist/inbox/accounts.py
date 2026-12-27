"""Keys and accounts."""
import re, shutil, time
import harness
from .. import gemini, history, keys, live, people, window
from . import on


@on("key")
def key_(m):
    old, live.key = live.key, m["key"].strip()
    try:
        if live.key: gemini.get_models()
        keys.save_key(live.key); history.keep(); window.out(saved=True)
    except gemini.Oops as e: live.key = old; window.out(refused=str(e))
    people.state()

@on("engine", "account")
def choose(m):
    """{engine} or {account: [agent, id]}"""
    e, i = m["account"] if "account" in m else (m["engine"], people.who(m["engine"]))
    if live.busy or not (e == "gemini" or e in harness.AGENTS) or not people.known(e, i): return
    live.engine, live.using[e] = e, i
    if e == "gemini" and "account" in m:
        live.key, live.models = keys.load_key(), []
        if live.key: people.later(gemini.fresh)
    history.keep(); people.state(); people.later(people.learn)

@on("add")
def add(m):
    """{add: [agent, name]}"""
    if not ("add" in m and not live.busy): return
    e, n = m["add"]; n = " ".join(str(n).split())[:40]
    if n and (e == "gemini" or e in harness.AGENTS):
        i = f"{time.time_ns():x}"; live.accounts.setdefault(e, []).append({"id": i, "name": n}); live.engine, live.using[e] = e, i
        if e == "gemini": live.key, live.models = "", []
        history.keep(); people.state()
        if e != "gemini": people.sign_in(e, i)

@on("remove")
def remove(m):
    """{remove: [agent, id]}: only accounts added here, with what they saved"""
    if not ("remove" in m and not live.busy): return
    e, i = m["remove"]
    if i and people.known(e, i) and re.fullmatch(r"[0-9a-f]+", i):
        if e == "gemini": now = live.using.get(e, ""); live.using[e] = i; keys.save_key(""); live.using[e] = now
        else: shutil.rmtree(harness.ROOMS / e / i, ignore_errors=True)
        live.accounts[e] = [a for a in live.accounts[e] if a["id"] != i]; live.infos.pop(f"{e}/{i}", None); live.sessions.pop(f"{e}/{i}", None)
        if live.using.get(e) == i:
            live.using[e] = ""
            if e == "gemini":
                live.key, live.models = keys.load_key(), []
                if live.key: people.later(gemini.fresh)
            else: people.later(people.learn)
        history.keep(); people.state()

@on("check")
def check_(m):
    for x in harness.AGENTS.values():
        for i in ["", *(a["id"] for a in live.accounts.get(x.id, []))]: people.later(people.check, x.id, i, 0 if m["check"] == "now" else 120)

@on("login")
def login(m):
    e, i = m["login"][:2] if isinstance(m["login"], list) else (live.engine, people.who())
    if e in harness.AGENTS and people.known(e, i): people.sign_in(e, i, m.get("way", "") if m.get("way") in ("key", "terminal") else "")

@on("unsign")
def unsign_(m):
    people.unsign("/".join(m["unsign"]))
