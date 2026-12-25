#!/usr/bin/env bash
# Accounts, limits and earlier conversations of the assistant, with stand-ins for Claude Code and Codex. Nothing leaves this computer.
set -uo pipefail
S=${SCRIPTS:-$HOME/.config/quickshell/scripts}; T=$(mktemp -d); mkdir -p "$T/bin" "$T/run"; chmod 700 "$T/run"
cat > "$T/bin/claude" <<'P'
#!/usr/bin/python3
import json, os, sys
a, d = sys.argv[1:], os.environ.get("CLAUDE_CONFIG_DIR", ""); me = d + "/me" if d else os.environ["HOME"] + "/me"; signed = os.path.exists(me)
say = lambda **m: print(json.dumps(m), flush=True)
if a[:2] == ["auth", "login"]:
    import time
    open(os.environ["HOME"] + "/logins", "a").write(" ".join(a) + " tty=" + str(sys.stdin.isatty()) + "\n"); time.sleep(.4)
    if os.path.exists(os.environ["HOME"] + "/refuse"): sys.exit(1)
    open(me, "w").write("x"); sys.exit()
if a[:2] == ["auth", "status"]: say(loggedIn=signed, **({"authMethod": "claude.ai", "email": ("second" if d else "first") + "@example.com", "subscriptionType": "max" if d else "pro"} if signed else {})); sys.exit()
if "/usage" in a:
    say(type="assistant", usage_report={"rate_limits": {"limits": [{"kind": "session", "percent": 12 if d else 97, "resets_at": "2030-01-01T00:00:00Z"}, {"kind": "weekly_scoped", "percent": 40, "resets_at": None, "scope": {"model": {"display_name": "Opus"}}}]}}); sys.exit()
q = sys.stdin.read(); open(os.environ["HOME"] + "/rules", "w").write(a[a.index("--system-prompt") + 1])
if not signed: say(type="result", is_error=True, result="Not logged in. Please run /login"); sys.exit(1)
if not d: say(type="result", is_error=True, result="You've hit your session limit"); sys.exit(1)
say(type="system", session_id="s-" + os.path.basename(d)); say(type="stream_event", event={"type": "content_block_delta", "delta": {"type": "text_delta", "text": ("resumed " if "--resume" in a else "new ") + ("KEY " if "ANTHROPIC_API_KEY" in os.environ else "") + ("knows " if "Q1" in q else "")}})
say(type="result", usage={"input_tokens": 1000, "cache_read_input_tokens": 200, "output_tokens": 34})
P
cat > "$T/bin/codex" <<'P'
#!/usr/bin/python3
import json, sys
for l in sys.stdin:
    m = json.loads(l)
    r = {"initialize": {}, "account/read": {"account": {"type": "chatgpt", "email": "c@example.com", "planType": "plus"}}, "account/rateLimits/read": {"rateLimitsByLimitId": {"codex": {"primary": {"usedPercent": 25, "windowDurationMins": 300, "resetsAt": 1900000000}, "secondary": {"usedPercent": 60, "windowDurationMins": 10080, "resetsAt": 1900000000000}}}}}.get(m["method"])
    if r is not None: print(json.dumps({"id": m["id"], "result": r}), flush=True)
P
chmod +x "$T/bin/"*; echo x > "$T/me"
HOME=$T XDG_CONFIG_HOME=$T/.config XDG_STATE_HOME=$T/state XDG_DATA_HOME=$T/data XDG_CACHE_HOME=$T/cache XDG_RUNTIME_DIR=$T/run PATH=$T/bin:/usr/bin ANTHROPIC_API_KEY=x python3 - "$S/assist.py" "$T" <<'P'
import json, os, subprocess, sys, threading, time
got, bad = [], 0
def start():
    global p
    p = subprocess.Popen([sys.executable, "-I", sys.argv[1]], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)
    threading.Thread(target=lambda q: [got.append(json.loads(l)) for l in q.stdout], args=(p,), daemon=True).start()
def say(**m): p.stdin.write(json.dumps(m) + "\n")
def wait(f, t=15):
    end = time.time() + t
    while time.time() < end:
        r = f()
        if r: return r
        time.sleep(.05)
def check(what, good):
    global bad; print(("ok   " if good else "FAIL ") + what); bad |= not good
state = lambda: next((g["state"] for g in reversed(got) if "state" in g), {}); chats = lambda: next((g["chats"] for g in reversed(got) if "chats" in g), [])
acc = lambda e: next((x["accounts"] for x in state().get("engines", []) if x["id"] == e), [])
count = lambda k: sum(k in g for g in got); text = lambda n: "".join(g.get("text", "") for g in got[n:])
def ask(q): n, d = len(got), count("done"); say(ask=q); wait(lambda: count("done") > d); return n
start(); say(engine="claude")
one = wait(lambda: next((a for a in acc("claude") if a.get("limits")), None)) or {}
check("who is signed in", one.get("who") == "first@example.com" and one.get("plan") == "Pro"); check("what is left", [(l["name"], l["used"]) for l in one.get("limits", [])] == [("This session", 97), ("This week, Opus", 40)] and one["limits"][0]["resets"] > 1.8e9)
n = ask("Q1 hello"); check("a reached limit offers another account", any(g.get("act") == "limit" for g in got[n:]))
open(sys.argv[2] + "/refuse", "w").close(); say(add=["claude", " Work  one "]); o = wait(lambda: next((g["signing"] for g in got if g.get("signing")), None)) or ["", "x"]
check("a new account signs in through the browser, with the plan, not a key", o[0] == "claude" and o[1] and acc("claude")[1]["name"] == "Work one" and acc("claude")[1]["on"] and not any("open" in g for g in got) and wait(lambda: os.path.exists(sys.argv[2] + "/logins")) and open(sys.argv[2] + "/logins").read() == "auth login --claudeai tty=False\n")
check("says so when it was not finished", bool(wait(lambda: next((g for g in got if g.get("unsigned")), None))) and not acc("claude")[1].get("in")); os.remove(sys.argv[2] + "/refuse")
say(login=o); time.sleep(.2); n = len(got); say(unsign=o); check("can be cancelled", wait(lambda: any("signing" in g and not g["signing"] for g in got[n:]))); time.sleep(.6); check("and then nobody is signed in", not acc("claude")[1].get("in"))
say(login=o, way="key"); k = wait(lambda: next((g["open"] for g in got if "open" in g), None)) or [""]; check("paying by use stays possible", k[-1] == "key")
say(login=o)
two = wait(lambda: next((a for a in acc("claude") if a["id"] and a.get("in") and a.get("limits")), None)) or {}
check("it is another person", two.get("who") == "second@example.com" and two.get("plan") == "Max" and two["limits"][0]["used"] == 12)
d = sys.argv[2] + "/state/ararya/accounts/claude/" + o[-1]; check("only you can read it", oct(os.stat(d).st_mode)[-3:] == "700")
n = ask("Q2 and now"); check("answers with the new account, not with a key from outside", "new knows" in text(n)); m = next((g["note"] for g in got[n:] if "note" in g), {}); check("what it took", (m.get("in"), m.get("out"), m.get("account")) == (1200, 34, "Work one"))
n = ask("Q3"); check("goes on in its conversation", "resumed" in text(n))
say(account=["claude", ""]); wait(lambda: acc("claude")[0]["on"]); n = ask("Q4"); check("the first account is itself again", any(g.get("act") == "limit" for g in got[n:]))
say(engine="codex"); c = wait(lambda: next((a for a in acc("codex") if a.get("limits")), None)) or {}
check("Codex: plan and limits", c.get("plan") == "Plus" and [(l["name"], l["used"], l["resets"]) for l in c["limits"]] == [("5 hours", 25, 1900000000), ("This week", 60, 1900000000)])
say(new=True); wait(lambda: got[-1].get("chat") == ""); say(account=["claude", o[-1]]); ask("Another thing"); wait(lambda: len(chats()) == 2)
check("a list of conversations", [c["title"] for c in chats()] == ["Another thing", "Q1 hello"])
n = len(got); say(chat=chats()[1]["id"]); v = wait(lambda: next((g["view"] for g in got[n:] if "view" in g), None)) or []; check("an earlier one opens", v and v[0].get("me") == "Q1 hello")
p.stdin.close(); p.wait(10); got.clear(); start(); v = wait(lambda: next((g["view"] for g in got if "view" in g), None)) or []; wait(lambda: len(acc("claude")) == 2 and chats()); check("all of it is there next time", v and v[0].get("me") == "Q1 hello" and acc("claude")[1]["on"] and len(chats()) == 2)
i = chats()[0]["id"]; say(forget=i); wait(lambda: len(chats()) == 1); check("forgets one", len(chats()) == 1 and not os.path.exists(sys.argv[2] + f"/state/ararya/chats/{i}.json"))
last = lambda k: next((g[k] for g in reversed(got) if k in g), None); files = lambda: sorted(os.listdir(sys.argv[2] + "/state/ararya/chats"))
say(undo=True); wait(lambda: len(chats()) == 2); check("deleting can be taken back", len(chats()) == 2 and i + ".json" in files())
say(rename=[i, "  My  name "]); say(pin=chats()[1]["id"]); wait(lambda: chats()[0].get("pin")); say(chat=i); wait(lambda: last("chat") == i)
n = ask("Q5"); check("a name you gave stays, pinned ones come first", [c["title"] for c in chats()] == ["Q1 hello", "My name"] and chats()[0]["pin"])
me = lambda: [v["me"] for v in last("view") if "me" in v]
d = count("done"); say(edit=[0, "Changed thing"]); wait(lambda: count("done") > d); say(chat=chats()[0]["id"]); wait(lambda: last("chat") != i); say(chat=i); wait(lambda: last("chat") == i); check("a changed question starts again from there", me() == ["Changed thing"])
d = count("done"); say(again=True); wait(lambda: count("done") > d); say(find="CHANGED thi"); f = wait(lambda: last("found")) or []; check("finds words in earlier conversations", [x["id"] for x in f] == [i] and "Changed thing" in f[0]["piece"])
open(sys.argv[2] + "/log.txt", "w").write("password=hunter2 broken pipe"); open(sys.argv[2] + "/pic", "wb").write(b"\x89PNG\0\0")
say(attach=sys.argv[2] + "/log.txt"); say(attach=sys.argv[2] + "/pic"); wait(lambda: last("unread")); t = last("attached") or {}; check("takes a text file, not a picture", t.get("name") == "log.txt" and "not a text file" in last("unread"))
d = count("done"); say(ask="What is this?", files=[t]); wait(lambda: count("done") > d); sent = next((g["sent"] for g in reversed(got) if g.get("step") == "Attached log.txt"), ""); check("what is attached goes without passwords", "broken pipe" in sent and "hunter2" not in sent)
say(style={"length": "short", "note": "I am a beginner"}); wait(lambda: state().get("style", {}).get("length") == "short"); n = ask("Q6"); check("answers the way you like", "beginner" in open(sys.argv[2] + "/rules").read() and "as few words" in open(sys.argv[2] + "/rules").read())
say(save=i); k = wait(lambda: last("kept")) or ""; check("saves it as a file", k.endswith("My name.md") and "**You:** Changed thing" in open(k).read())
say(wipe=True); wait(lambda: len(chats()) == 1); check("clears all but the pinned", [c["title"] for c in chats()] == ["Q1 hello"] and len(files()) == 1 and last("view") == [])
say(undo=True); wait(lambda: len(chats()) == 2); check("and brings them back", len(files()) == 2)
say(remove=["claude", "../../x"]); say(remove=["claude", o[-1]]); wait(lambda: len(acc("claude")) == 1); check("removes an account with its folder", len(acc("claude")) == 1 and acc("claude")[0]["on"] and not os.path.exists(d) and os.path.exists(sys.argv[2] + "/me"))
p.stdin.close(); p.wait(10); sys.exit(bad)
P
r=$?; rm -rf "$T"; exit $r
