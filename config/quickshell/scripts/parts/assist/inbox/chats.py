"""The list of conversations."""
import json, re, time
from .. import history, live, window
from ..base import STATE, text
from . import on


@on("find")
def find(m):
    q = str(m["find"]).strip(); window.out(found=history.search(q) if len(q) > 1 else None, find=q)

@on("words")
def words(m):
    window.out(words=history.as_text(m["words"] or live.chat)[1])

@on("save")
def save(m):
    if not ("save" in m and (m["save"] or live.chat) and re.fullmatch(r"[0-9a-f]+", str(m["save"] or live.chat))): return
    try: window.out(kept=history.save_as(m["save"] or live.chat))
    except OSError as e: window.out(unread="It could not be saved: " + str(e.strerror))

@on("rename", "pin")
def rename_or_pin(m):
    i = m["rename"][0] if "rename" in m else m["pin"]; c = next((c for c in live.chats if c["id"] == i), None)
    if not c: return
    if "pin" in m: c["pin"] = not c.get("pin"); history.order()
    else: t = " ".join(str(m["rename"][1]).split())[:80]; c.update({"title": t or c["title"], "named": bool(t)})
    history.keep_settings(); history.tell_chats()

@on("wipe")
def wipe(m):
    if not (m.get("wipe") and not live.busy): return
    history.drop({c["id"] for c in live.chats if not c.get("pin")}); history.keep_settings(); history.tell_chats()

@on("undo")
def undo(m):
    if not (m.get("undo") and live.gone and not live.busy): return
    for c, t in live.gone: history.put(history.CHATS / (c["id"] + ".json"), json.loads(t)); live.chats.append(c)
    back = live.gone[0][0]["id"] if len(live.gone) == 1 and not live.view else ""; live.gone = []; history.order()
    if back and history.open_chat(back): window.out(view=live.view)
    history.keep_settings(); history.tell_chats()

@on("new")
def new(m):
    if not (m.get("new") and not live.busy): return
    live.view, live.talk, live.sessions, live.chat = [], [], {}, ""; history.keep(); window.out(view=[]); history.tell_chats()

@on("chat")
def open_(m):
    if not ("chat" in m and not live.busy and re.fullmatch(r"[0-9a-f]+", str(m["chat"]))): return
    if history.open_chat(m["chat"]): history.put(STATE / "assistant.json", {**json.loads(text(STATE / "assistant.json", 20_000_000) or "{}"), "chat": live.chat, "time": time.time()}); window.out(view=live.view); history.tell_chats()

@on("forget")
def forget(m):
    if not ("forget" in m and not (live.busy and m["forget"] == live.chat) and any(c["id"] == m["forget"] for c in live.chats)): return
    history.drop({m["forget"]}); history.keep_settings(); history.tell_chats()
