"""Conversations: kept, opened, searched, saved and deleted."""
import json, os, re, time
from pathlib import Path
from . import live, private, window
from .base import HOME, sh, STATE, text

CHATS = STATE / "chats"

def put(f, d):
    f.parent.mkdir(parents=True, exist_ok=True, mode=0o700); t = f.with_suffix(".new")
    with open(os.open(t, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as o: json.dump(d, o)
    t.replace(f)

def order(): live.chats.sort(key=lambda c: (not c.get("pin"), -c["time"]))

def keep():
    if live.view:
        if not live.chat: live.chat = f"{time.time_ns():x}"
        c = next((c for c in live.chats if c["id"] == live.chat), None)
        if not c: c = {"id": live.chat, "title": ""}; live.chats.append(c)
        if not c.get("named"): c["title"] = " ".join(next((v["me"] for v in live.view if v.get("me")), "Conversation").split())[:80]
        c["time"] = time.time(); order()
        put(CHATS / (live.chat + ".json"), {"view": live.view[-400:], "talk": live.talk, "sessions": live.sessions})
        for old in live.chats[200:]: (CHATS / (old["id"] + ".json")).unlink(missing_ok=True)
        del live.chats[200:]
    put(STATE / "assistant.json", {"model": live.model, "engine": live.engine, "picks": live.picks, "accounts": live.accounts, "using": live.using, "chats": live.chats, "chat": live.chat, "style": live.style, "time": time.time()})

def keep_settings(): put(STATE / "assistant.json", {**json.loads(text(STATE / "assistant.json", 20_000_000) or "{}"), "model": live.model, "engine": live.engine, "picks": live.picks, "accounts": live.accounts, "using": live.using, "chats": live.chats, "chat": live.chat, "style": live.style, "time": time.time()})
def tell_chats(): window.out(chats=live.chats, chat=live.chat)

def open_chat(i):
    try: d = json.loads(text(CHATS / (i + ".json"), 20_000_000)); live.view, live.talk, live.sessions, live.chat = d["view"], d["talk"], d.get("sessions", {}), i
    except (ValueError, KeyError): return False
    return True

def pairs():
    """Every question that got an answer, with it."""
    got = []
    for v in live.view:
        if "me" in v: got.append([v, ""])
        elif v.get("text") and got: got[-1][1] += ("\n\n" if got[-1][1] else "") + v["text"]
    return [p for p in got if p[1]]

def cut(at):
    """Goes back to before one of the entries; whoever answers next only hears what is left."""
    live.view, live.sessions = live.view[:at], {}
    live.talk = [t for v, said in pairs() for t in ({"role": "user", "parts": [{"text": private.hide(v["me"]) + v.get("more", "")}]}, {"role": "model", "parts": [{"text": said}]})]

def drop(ids):
    """Deletes conversations. They can be taken back until the window closes."""
    live.gone = []
    for c in [c for c in live.chats if c["id"] in ids]:
        f = CHATS / (c["id"] + ".json"); t = text(f, 20_000_000); f.unlink(missing_ok=True)
        if t: live.gone.append((c, t))
    live.chats = [c for c in live.chats if c["id"] not in ids]
    if live.chat in ids: live.view, live.talk, live.sessions, live.chat = [], [], {}, ""; window.out(view=[])
    window.out(gone=len(live.gone))

def as_text(i):
    """A conversation as Markdown: (title, words)."""
    c = next((c for c in live.chats if c["id"] == i), {"title": "Conversation"}); v = live.view
    if i != live.chat:
        try: v = json.loads(text(CHATS / (i + ".json"), 20_000_000))["view"]
        except (ValueError, KeyError): v = []
    t = [f"# {c['title']}"]
    for e in v:
        if "me" in e: t.append("**You:** " + e["me"] + "".join(f"\n\n*With {n}*" for n in e.get("with", [])))
        elif e.get("text"): t.append(e["text"].strip())
        elif e.get("card"): t.append(e["card"].get("title", "") + (f"\n\n```sh\n{e['card']['command']}\n```" if e["card"].get("command") else ""))
    return c["title"], "\n\n".join(t) + "\n"

def save_as(i):
    d = Path(sh("xdg-user-dir", "DOWNLOAD")); d = d if d.is_absolute() and d.is_dir() else HOME
    title, t = as_text(i); name = re.sub(r"[^\w .-]+", " ", title).strip(" .")[:60] or "Conversation"; f = d / (name + ".md"); n = 1
    while f.exists(): n += 1; f = d / f"{name} {n}.md"
    f.write_text(t); return str(f)

def search(q):
    q, hits = q.casefold(), []
    for c in live.chats:
        try: v = live.view if c["id"] == live.chat else json.loads(text(CHATS / (c["id"] + ".json"), 20_000_000))["view"]
        except (ValueError, KeyError): continue
        for w in (" ".join((e.get("me") or e.get("text") or "").split()) for e in v):
            at = w.casefold().find(q)
            if at >= 0: hits.append({**c, "piece": ("..." if at > 24 else "") + w[max(0, at - 24):at + 70]}); break
        else:
            if q in c["title"].casefold(): hits.append({**c, "piece": ""})
    return hits[:60]
