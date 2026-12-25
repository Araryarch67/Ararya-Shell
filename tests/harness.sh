#!/usr/bin/env bash
# The assistant with the coding agents that are installed, against a stand-in for their services. Nothing leaves this computer.
# harness.sh [claude opencode codex gemini-cli]
set -uo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd); S=${SCRIPTS:-$HOME/.config/quickshell/scripts}; T=$(mktemp -d); bad=0
ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; bad=1; }
one() {
    local id=$1 port=$2 h=$T/$1 log=$T/$1.log; mkdir -p "$h/run" "$h/.codex" "$h/.config/opencode" "$h/.gemini"; chmod 700 "$h/run"
    python3 "$here/mock_ai.py" "$port" "$log" & local mock=$!; sleep .7
    printf 'model = "gpt-5-codex"\nmodel_provider = "mock"\n[model_providers.mock]\nname = "mock"\nbase_url = "http://127.0.0.1:%s/v1"\nwire_api = "responses"\n' "$port" > "$h/.codex/config.toml"
    echo '{"model":"mock/m","providers":{"mock":{"package":"@opencode/ai/providers/openai-compatible","settings":{"baseURL":"http://127.0.0.1:'"$port"'/v1","apiKey":"x"},"models":{"m":{}}}}}' > "$h/.config/opencode/opencode.json"
    echo '{"security":{"auth":{"selectedType":"gemini-api-key"}}}' > "$h/.gemini/settings.json"
    HOME=$h XDG_CONFIG_HOME=$h/.config XDG_STATE_HOME=$h/state XDG_DATA_HOME=$h/data XDG_CACHE_HOME=$h/cache XDG_RUNTIME_DIR=$h/run ANTHROPIC_BASE_URL=http://127.0.0.1:$port ANTHROPIC_API_KEY=x GEMINI_API_KEY=x GOOGLE_GEMINI_BASE_URL=http://127.0.0.1:$port \
        CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1 python3 - "$S/assist.py" "$id" "$log" <<'P'
import json, subprocess, sys, threading, time
p = subprocess.Popen([sys.executable, "-I", sys.argv[1]], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1); got = []
threading.Thread(target=lambda: [got.append(json.loads(l)) for l in p.stdout], daemon=True).start()
def say(**m): p.stdin.write(json.dumps(m) + "\n")
def done(n, t=80):
    end = time.time() + t
    while time.time() < end and sum("done" in g for g in got) < n: time.sleep(.1)
def check(what, good): print(("ok   " if good else "FAIL ") + sys.argv[2] + ": " + what); return good
say(engine=sys.argv[2]); say(ask="Q1 my address is me@example.com"); done(1); first = list(got); say(ask="Q2 and now?"); done(2)
text = lambda g: "".join(x.get("text", "") for x in g); log = [json.loads(l) for l in open(sys.argv[3])]; main = [l for l in log if any(t and t.endswith("look") for t in l["tools"])]
good = [check("answers", "All good, first." in text(first)), check("reads through the assistant", any(x.get("step", "").startswith("Looked at") and x.get("sent") for x in first)),
    check("a command becomes a button", any(x.get("card", {}).get("command") == "echo hello" for x in first)),
    check("remembers the conversation", "All good, second." in text(got[len(first):]) and "Q1" in main[-1]["said"] if main else False),
    check("private things are out", "me@example.com" not in json.dumps(log)), check("knows its role", bool(main) and "assistant of Ararya Shell" in main[0]["system"] + main[0]["said"])]
extra = sorted({t for l in log for t in l["tools"] if t and not any(t.endswith(x) for x in ("list_mcp_resources", "list_mcp_resource_templates", "read_mcp_resource", "list_agent_models", "check_up", "look", "logs", "read_config", "packages", "dev", "app", "open", "act", "propose_repair", "propose_command"))})
print("     other tools it has:", extra or "none")
good.append(check("no shell and no files", not [t for t in extra if any(w in t.lower() for w in ("bash", "shell", "exec", "write", "edit", "read", "glob", "grep", "fetch", "image", "agent"))]))
if not all(good): print([{k: str(v)[:300] for k, v in x.items()} for x in got if "state" not in x][:14])
p.stdin.close(); p.wait(10); sys.exit(not all(good))
P
    local r=$?; kill $mock; return $r
}
n=0; pids=()
for a in "${@:-claude}"; do n=$((n + 1)); one "$a" $((8990 + n)) > "$T/$a.out" 2>&1 & pids+=($!); done
for p in "${pids[@]}"; do wait "$p" || bad=1; done; cat "$T"/*.out; rm -rf "$T"; exit $bad
