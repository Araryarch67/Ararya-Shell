#!/usr/bin/env bash
# The Ararya apps for an AI, over MCP and in the assistant: what may be read, and that nothing is done without a yes. The shell and the notification are stand-ins.
set -euo pipefail
S=${SCRIPTS:-$HOME/.config/quickshell/scripts}; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; mkdir -p "$T"/{home,bin,run}; : > "$T/did"
export HOME=$T/home XDG_CONFIG_HOME=$T/home/.config XDG_STATE_HOME=$T/home/state XDG_RUNTIME_DIR=$T/run T PATH=$T/bin:$PATH
printf '#!/bin/bash\necho "$*" >> "$T/did"\n' > "$T/bin/qs"; printf '#!/bin/bash\nprintf "%%s\\n" "$@" > "$T/asked"; cat "$T/answer"\n' > "$T/bin/notify-send"; chmod +x "$T"/bin/*
python3 -I - "$S" "$T" <<'P'
import json, subprocess, sys, time
from pathlib import Path
S, T = sys.argv[1], Path(sys.argv[2]); bad = 0
def ok(what, good, more=""):
    global bad
    print(("ok   " if good else "FAIL ") + what, "" if good else more); bad |= not good
def talk(*calls):
    l = [dict(jsonrpc="2.0", id=0, method="initialize", params=dict(protocolVersion="2025-06-18", clientInfo=dict(name="Agent <b>X</b>")))] + [dict(jsonrpc="2.0", id=i + 1, method="tools/call", params=dict(name=n, arguments=a)) for i, (n, a) in enumerate(calls)] + [dict(jsonrpc="2.0", id=99, method="tools/list")]
    r = subprocess.run([sys.executable, "-I", S + "/assist.py", "mcp"], input="".join(json.dumps(x) + "\n" for x in l), capture_output=True, text=True, timeout=50)
    d = {x["id"]: x["result"] for x in map(json.loads, r.stdout.splitlines())}; return [d[i + 1]["content"][0]["text"] for i in range(len(calls))], d[99]["tools"]
did = lambda: (T / "did").read_text()
(T / "answer").write_text("yes\n"); r, tools = talk(("act", dict(action="theme", name="wallpaper")))
ok("a yes does it, once", r[0].startswith("Done") and did() == "ipc call theme set wallpaper\n", (r, did()))
a = (T / "asked").read_text(); ok("the notification says who asks and what for", "Agent bXb asks\n" in a and "Change the colors to wallpaper" in a, a)
for word in ("no\n", "", "yes please\n"):
    (T / "did").write_text(""); (T / "answer").write_text(word); r, _ = talk(("act", dict(action="theme", name="wallpaper"))); ok(f"{word.strip() or 'no answer'!r} does nothing", r[0].startswith("Not done") and not did(), (r, did()))
(T / "answer").write_text("yes\n"); (T / "asked").unlink()
wrong = [dict(action="rm", name="x"), dict(action="theme", name="--help"), dict(action="theme", name="a\nb"), dict(action="site_stop", name="../x"), dict(action="game_play", name="-x"), dict(action="service_start", name="sshd"), dict(action="focus", value="5; ls"), dict(action="site_new", name="x", value="evil/package")]
r, _ = talk(*[("act", w) for w in wrong]); ok("what is not on the list is refused before anyone is asked", not (T / "asked").exists() and not did() and not any(x.startswith("Done") for x in r), (r, did()))
ok("only act says that it changes something", [t["name"] for t in tools if not t["annotations"]["readOnlyHint"]] == ["act"], tools)
p = subprocess.Popen([sys.executable, "-I", S + "/assist.py"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)
for m in (dict(act=["theme", "wallpaper", ""], id="7-1", title="Change the colors"), dict(act=["rm", "x", ""], id="7-2", title="x")): p.stdin.write(json.dumps(m) + "\n")
got, end = {}, time.time() + 15
while len(got) < 2 and time.time() < end:
    m = json.loads(p.stdout.readline())
    if m.get("ran"): got[m["ran"]] = m["code"]
p.stdin.close(); p.wait(10); ok("the button in the assistant does the same, and checks again", got == {"7-1": 0, "7-2": 1} and did() == "ipc call theme set wallpaper\n", (got, did()))
sys.exit(bad)
P
