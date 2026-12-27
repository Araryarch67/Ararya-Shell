"""Answers from Google Gemini."""
import json, re, sys, time, urllib.request
from . import answering, history, live, people, rulebook, toolbox, window
from .base import API

class Oops(Exception):
    def __init__(s, words, act=""): super().__init__(words); s.act = act

def call(path, body=None):
    q = urllib.request.Request(API + path, data=json.dumps(body).encode() if body else None, headers={"x-goog-api-key": live.key, "Content-Type": "application/json"})
    try: live.answer = urllib.request.urlopen(q, timeout=90); return live.answer
    except urllib.error.HTTPError as e:
        try: d = json.loads(e.read()); m = (d[0] if isinstance(d, list) else d).get("error", {})
        except ValueError: m = {}
        why = json.dumps(m)
        if e.code == 401 or re.search("API_KEY_INVALID|API key (not valid|expired)", why, re.I): raise Oops("Google does not accept this API key. A new key can take a minute to start working.", "key")
        if e.code == 403: raise Oops(m.get("message") or "This key may not use Gemini.", "key")
        if e.code == 429: raise Oops("Google's limit for this key and model is reached. Wait a little, or choose another model.", "limit")
        if e.code == 404: raise Oops("This model is not available any more. Choose another one.", "model")
        if e.code >= 500: raise Oops("Gemini is busy right now. Try again in a moment.")
        raise Oops(m.get("message") or f"Google answered with error {e.code}.")
    except (urllib.error.URLError, OSError, ValueError): raise Oops("No connection to Google. Check your internet: Settings, Internet.")

def get_models():
    got, page = [], ""
    while True:
        with call("models?pageSize=200" + ("&pageToken=" + urllib.parse.quote(page) if page else "")) as r: d = json.load(r)
        got += d.get("models", []); page = d.get("nextPageToken")
        if not page or len(got) > 1000: break
    live.models = [{"id": m["name"][7:], "name": m.get("displayName") or m["name"][7:]} for m in got if "generateContent" in m.get("supportedGenerationMethods", []) and m["name"].startswith("models/gemini-") and not re.search("image|tts|audio|live|embedding|robotics|computer|vision", m["name"])]
    if not any(m["id"] == live.model for m in live.models):
        flash = sorted((m["id"] for m in live.models if re.fullmatch(r"gemini-[\d.]+-flash", m["id"])), key=lambda i: [int(x) for x in re.findall(r"\d+", i)], reverse=True)
        live.model = (flash or [m["id"] for m in live.models if "flash" in m["id"]] or [m["id"] for m in live.models] or [""])[0]

def body():
    t = live.talk
    while len(json.dumps(t)) > 400_000 and len(t) > 2:         # forget the oldest question with all that belongs to it
        t = t[1:]
        while t and not any("text" in p for p in t[0]["parts"] if t[0]["role"] == "user"): t = t[1:]
    return {"systemInstruction": {"parts": [{"text": rulebook.rules() + f"\nToday is {time.strftime('%A, %d %B %Y, %H:%M')}."}]}, "contents": t, "tools": [{"functionDeclarations": toolbox.ASKS}]}

def turn():
    """One answer from Gemini, as it arrives. Returns its parts; signatures in them have to go back unchanged."""
    parts, why, said, u = [], "", False, {}
    with call(f"models/{live.model}:streamGenerateContent?alt=sse", body()) as r:
        for raw in r:
            if live.stop.is_set(): break
            if not raw.startswith(b"data:"): continue
            d = json.loads(raw[5:])
            if d.get("error"): raise Oops(d["error"].get("message") or "Gemini stopped.")
            if d.get("promptFeedback", {}).get("blockReason"): why = "Google's filter did not let this through."
            u = d.get("usageMetadata") or u
            c = (d.get("candidates") or [{}])[0]
            for p in c.get("content", {}).get("parts", []):
                last = parts[-1] if parts else {}
                if set(p) == {"text"} and set(last) == {"text"}: last["text"] += p["text"]
                else: parts.append(dict(p))
                if p.get("text") and not p.get("thought"):
                    if not said: live.view.append({"text": ""}); said = True
                    live.view[-1]["text"] += p["text"]; window.out(text=p["text"])
            if c.get("finishReason") not in (None, "STOP"): why = "The answer got too long." if c["finishReason"] == "MAX_TOKENS" else "Google stopped the answer (" + c["finishReason"].lower().replace("_", " ") + ")."
    live.spent = [live.spent[0] + u.get("promptTokenCount", 0), live.spent[1] + u.get("candidatesTokenCount", 0) + u.get("thoughtsTokenCount", 0)]
    parts = [p for p in parts if p.get("text") != "" or len(p) > 1]
    if not parts and not live.stop.is_set(): raise Oops(why or "Gemini gave no answer. Try again.")
    return parts

def work(question):
    live.spent, live.since = [0, 0], time.time(); live.sessions = {}; start = len(live.talk); live.talk.append({"role": "user", "parts": [{"text": question}]})
    try:
        if not live.model: get_models(); people.state()
        for n in range(12):
            parts = turn()
            if live.stop.is_set(): break
            live.talk.append({"role": "model", "parts": parts}); calls = [p["functionCall"] for p in parts if p.get("functionCall")]
            if not calls: break
            back = []
            for c in calls:
                name, args = c.get("name", ""), c.get("args") or {}
                f, step = toolbox.TOOLS.get(name, (None, None))
                if f and step: window.out(doing=step(args))
                r = toolbox.one_tool(name, args)
                if f and step: s = {"step": step(args), "sent": r}; live.view.append(s); window.out(**s)
                back.append({"functionResponse": {"name": name, **({"id": c["id"]} if c.get("id") else {}), "response": {"result": r}}})
                if live.stop.is_set(): break
            if live.stop.is_set(): break
            if n == 9: back.append({"text": "(Enough looking. Answer now with what you know.)"})
            live.talk.append({"role": "user", "parts": back})
    except Oops as e: answering.fail(str(e), e.act)
    except Exception as e:
        if not live.stop.is_set(): answering.fail("The connection broke off."); print(repr(e), file=sys.stderr)
    # only whole exchanges stay: a question without its answer would be refused next time
    if live.talk[-1]["role"] == "user" or any(p.get("functionCall") for p in live.talk[-1]["parts"]):
        said = "".join(v.get("text", "") for v in live.view[max((i for i, v in enumerate(live.view) if "me" in v), default=0):]); del live.talk[start + 1:]
        if said: live.talk.append({"role": "model", "parts": [{"text": said + " (stopped)"}]})
        else: del live.talk[start:]
    if live.view and "text" in live.view[-1]: answering.note(live.model)
    live.busy = False; history.keep(); history.tell_chats(); window.out(done=True)

def fresh():
    """Asks Google for its models."""
    try: get_models(); people.state()
    except Oops: pass
