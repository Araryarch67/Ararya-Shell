"""The assistant with a coding agent you already use: Claude Code, OpenCode, Codex or Gemini CLI. Used by assist.py.

Each one runs with its own tools switched off: no shell, no files, no web. All it gets are the tools of assist.py, through
MCP (assist.py mcp), so it reads the same things with the same private parts taken out, and a command is still only a button."""
import json, os, re, shutil, subprocess, threading, time, tomllib
from datetime import datetime
from pathlib import Path

HOME = Path.home()
CONF = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
ROOMS = Path(os.environ.get("XDG_STATE_HOME") or HOME / ".local/state") / "ararya/accounts"          # one folder for each account you add
BINS = [HOME / p for p in (".local/bin", ".claude/local", ".opencode/bin", ".bun/bin", ".npm-global/bin", ".local/share/pnpm", ".cargo/bin")]
# what the tools need to look at this session; some agents start MCP servers with almost nothing
NEED = ("HOME", "PATH", "USER", "LANG", "XDG_RUNTIME_DIR", "XDG_CONFIG_HOME", "XDG_STATE_HOME", "XDG_DATA_HOME", "XDG_CURRENT_DESKTOP", "XDG_SESSION_TYPE", "DBUS_SESSION_BUS_ADDRESS", "WAYLAND_DISPLAY", "HYPRLAND_INSTANCE_SIGNATURE")

def find(name): return shutil.which(name) or next((str(b / name) for b in BINS if os.access(b / name, os.X_OK) and (b / name).is_file()), "")
def surroundings(): return {k: os.environ[k] for k in NEED if os.environ.get(k)}

def say(cmd, env, cwd=None, t=30):
    """What a program prints, or nothing."""
    try: return subprocess.run(cmd, env=env, cwd=cwd, stdin=subprocess.DEVNULL, capture_output=True, text=True, errors="replace", timeout=t).stdout
    except (OSError, subprocess.TimeoutExpired): return ""
def load(t, other):
    try: d = json.loads(t); return d if isinstance(d, type(other)) else other
    except ValueError: return other
def number(v): return v if isinstance(v, (int, float)) and not isinstance(v, bool) else 0
def used(i, o): return "used", {"in": int(number(i)), "out": int(number(o))}

class Agent:
    """command() gives the arguments, extra environment and what goes in on stdin; read() turns a line it prints into (kind, value).
    An account is a folder of its own, in the variable each program has for that. The first one, "", is what the program uses anyway."""
    models = [{"id": "", "name": "Its own default"}]
    login = []                     # what to open in a terminal to sign in
    own = ""                       # the variable that says where its account is
    quiet = False                  # signs in through the browser alone, without a terminal
    def signed(s, env): return False       # an account of its own is there, so a key in the environment does not win over it
    keys = ()                      # keys in the environment that would win over an account
    limits = ""                    # why there are no limits to show
    def path(s): return find(s.bin)
    def list(s, env): return s.models
    def env(s, account):
        """The environment for one account."""
        e = dict(os.environ)
        if account:
            d = ROOMS / s.id / account; d.mkdir(parents=True, exist_ok=True, mode=0o700); e[s.own] = str(d)
        if account or s.signed(e):
            for k in s.keys: e.pop(k, None)
        return {k: v for k, v in e.items() if not k.startswith(("CLAUDECODE", "CLAUDE_CODE_ENTRYPOINT", "CLAUDE_CODE_SSE"))}
    def signing(s, account, way=""): return [s.path(), *s.login]
    def look(s, env, room): return {}      # {in: signed in, who, plan, limits: [{name, used, resets}]}; costs nothing at the provider

class Claude(Agent):
    id, name, bin, site, to = "claude", "Claude Code", "claude", "https://code.claude.com/docs/en/setup", "Anthropic"
    models = Agent.models + [{"id": m, "name": m.title()} for m in ("fable", "opus", "sonnet", "haiku")]
    # Claude Code signs in by itself, on the page of Anthropic. Nothing of that passes through here
    quiet = True
    def signed(s, env): return (Path(env.get("CLAUDE_CONFIG_DIR") or HOME / ".claude") / ".credentials.json").is_file()
    def signing(s, account, way=""): return [s.path(), "auth", "login", "--console" if way == "key" else "--claudeai"]
    login, own, keys = ["auth", "login"], "CLAUDE_CONFIG_DIR", ("ANTHROPIC_API_KEY", "ANTHROPIC_AUTH_TOKEN", "CLAUDE_CODE_OAUTH_TOKEN")
    limits = "Limits are shown for Claude plans. An API key is paid by use."
    def look(s, env, room):
        d = load(say([s.path(), "auth", "status"], env, room), {})
        if "loggedIn" not in d: return {}
        got = {"in": d["loggedIn"], "who": d.get("email") or "", "plan": str(d.get("subscriptionType") or ("API key" if "key" in str(d.get("authMethod")).lower() else "")).title().replace("Api Key", "API key")}
        if not d["loggedIn"]: return got
        # /usage is answered by the program itself, no model is asked
        for l in say([s.path(), "-p", "/usage", "--output-format", "stream-json", "--verbose", "--tools", "", "--strict-mcp-config", "--setting-sources", "user", "--no-session-persistence"], env, room, 45).splitlines():
            for x in ((load(l, {}).get("usage_report") or {}).get("rate_limits") or {}).get("limits") or []:
                what = (((x.get("scope") or {}).get("model") or (x.get("scope") or {}).get("surface")) or {}).get("display_name", "")
                name = {"session": "This session", "weekly_all": "This week", "weekly_scoped": "This week"}.get(x.get("kind"), str(x.get("kind", "")).replace("_", " ").capitalize())
                try: end = datetime.fromisoformat(x["resets_at"]).timestamp() if x.get("resets_at") else 0
                except ValueError: end = 0
                got.setdefault("limits", []).append({"name": name + (", " + what if what else ""), "used": number(x.get("percent")), "resets": end})
        return got
    def command(s, rules, server, q, session, model, room, env):
        mcp = {"mcpServers": {"ararya": {"command": server[0], "args": server[1:], "env": surroundings()}}}
        a = [s.path(), "-p", "--output-format", "stream-json", "--verbose", "--include-partial-messages", "--tools", "", "--strict-mcp-config", "--mcp-config", json.dumps(mcp),
             "--allowedTools", "mcp__ararya__*", "--permission-mode", "dontAsk", "--setting-sources", "user", "--disable-slash-commands", "--system-prompt", rules]
        return a + (["--model", model] if model else []) + (["--resume", session] if session else []), {}, q
    def read(s, d):
        if d.get("session_id"): yield "session", d["session_id"]
        e = d.get("event") or {}
        if d.get("type") == "stream_event" and not d.get("parent_tool_use_id"):
            if e.get("type") == "content_block_delta" and e["delta"].get("type") == "text_delta": yield "text", e["delta"]["text"]
            if e.get("type") == "content_block_start" and e.get("content_block", {}).get("type") == "text": yield "part", ""
        if d.get("type") == "assistant":
            for c in d.get("message", {}).get("content", []):
                if c.get("type") == "tool_use": yield "tool", c.get("name", "")
        if d.get("type") == "rate_limit_event" and (d.get("rate_limit_info") or {}).get("status") != "allowed": yield "limit", ""
        if d.get("type") == "result": u = d.get("usage") or {}; yield used(sum(number(u.get(k)) for k in ("input_tokens", "cache_creation_input_tokens", "cache_read_input_tokens")), u.get("output_tokens"))
        if d.get("type") == "result" and d.get("is_error"): yield "error", d.get("result") or " ".join(map(str, d.get("errors") or [])) or d.get("subtype", "")

class OpenCode(Agent):
    id, name, bin, site, to = "opencode", "OpenCode", "opencode", "https://opencode.ai/docs", "the provider chosen in OpenCode"
    login, own = ["auth", "login"], "XDG_DATA_HOME"
    limits = "OpenCode does not tell limits. The page of your provider shows them."
    # the service in the background belongs to the first account
    def signing(s, account, way=""): return [s.path(), *(["--standalone"] if account else []), *s.login]
    def look(s, env, room):
        d = load(say([s.path(), "--standalone", "auth", "list", "--format", "json"], env, room), [])
        who = sorted({str(x.get("name") or x.get("integrationID") or x.get("id") or "")[:40] for x in d if isinstance(x, dict)} - {""})
        return {"in": bool(d) or None, "who": ", ".join(who)}
    def list(s, env): return Agent.models + [{"id": m, "name": m.split("/", 1)[1]} for m in say([s.path(), *(["--standalone"] if env.get(s.own) != os.environ.get(s.own) else []), "models"], env, t=20).split() if re.fullmatch(r"[\w.@:-]+/[\w./@:-]+", m)][:300]
    def command(s, rules, server, q, session, model, room, env):
        only = [{"action": "*", "resource": "*", "effect": "deny"}, {"action": "ararya_*", "resource": "*", "effect": "allow"}]
        conf = {"default_agent": "ararya", "permissions": only, "agents": {"ararya": {"description": "Ararya Assistant", "mode": "primary", "system": rules, "permissions": only}},
                "mcp": {"servers": {"ararya": {"type": "local", "command": server, "environment": surroundings(), "codemode": False}}}}
        a = [s.path(), "run", "--standalone", "--format", "json", "--agent", "ararya", "--title", "Ararya Assistant"]
        return a + (["--model", model] if model else []) + (["--session", session] if session else []) + ["--", q], {"OPENCODE_CONFIG_CONTENT": json.dumps(conf)}, ""
    def read(s, d):
        if d.get("sessionID"): yield "session", d["sessionID"]
        if d.get("type") == "text": yield "part", ""; yield "text", d.get("part", {}).get("text", "")
        if d.get("type") == "tool_use": yield "tool", d.get("part", {}).get("tool", "")
        if d.get("type") == "step_finish": t = d.get("part", {}).get("tokens") or {}; c = t.get("cache") or {}; yield used(number(t.get("input")) + number(c.get("read")) + number(c.get("write")), number(t.get("output")) + number(t.get("reasoning")))
        if d.get("type") == "error": e = d.get("error") or {}; yield "error", e.get("message") or (e.get("data") or {}).get("message") or json.dumps(e)

class Codex(Agent):
    id, name, bin, site, to = "codex", "Codex", "codex", "https://developers.openai.com/codex/cli", "OpenAI"
    login, own, keys = ["login"], "CODEX_HOME", ("OPENAI_API_KEY", "CODEX_API_KEY")
    limits = "Limits are shown for ChatGPT plans. An API key is paid by use."
    def look(s, env, room):
        try: p = subprocess.Popen([s.path(), "app-server"], env=env, cwd=room, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, errors="replace")
        except OSError: return {}
        late = threading.Timer(25, p.kill); late.start(); got = {}
        def tell(**m): p.stdin.write(json.dumps(m) + "\n"); p.stdin.flush()
        try:
            tell(id=1, method="initialize", params={"clientInfo": {"name": "ararya-shell", "version": "1"}})
            for l in p.stdout:
                m = load(l, {}); r = m.get("result") or {}
                if m.get("method"): continue
                if m.get("id") == 1: tell(method="initialized", params={}); tell(id=2, method="account/read", params={"refreshToken": False})
                elif m.get("id") == 2:
                    a = r.get("account") or {}; got = {"in": bool(a) or (None if r.get("requiresOpenaiAuth") is False else False), "who": a.get("email") or "", "plan": "API key" if a.get("type") == "apiKey" else str(a.get("planType") or "").replace("_", " ").title()}
                    if a.get("type") != "chatgpt": break
                    tell(id=3, method="account/rateLimits/read")
                elif m.get("id") == 3:
                    for i, b in (r.get("rateLimitsByLimitId") or {"codex": r.get("rateLimits") or {}}).items():
                        for w in (b.get("primary"), b.get("secondary")):
                            if not w: continue
                            n, end = number(w.get("windowDurationMins")), number(w.get("resetsAt")); end = end / 1000 if end > 1e11 else end
                            name = "This week" if n == 10080 else f"{n // 1440} days" if n >= 2880 else f"{n // 60} hours" if n >= 60 else "Limit"
                            got.setdefault("limits", []).append({"name": name + ("" if i == "codex" else ", " + (b.get("limitName") or i)), "used": number(w.get("usedPercent")), "resets": end})
                    break
        except OSError: pass
        finally:
            late.cancel(); p.kill(); p.wait()
        return got
    def command(s, rules, server, q, session, model, room, env):
        # its config is left out, because it can add tools; only the model and where it comes from are taken over
        try: mine = tomllib.loads((Path(env.get("CODEX_HOME") or HOME / ".codex") / "config.toml").read_text())
        except (OSError, ValueError): mine = {}
        put = {"sandbox_mode": "read-only", "approval_policy": "never", "web_search": "disabled", "features.shell_tool": False, "features.unified_exec": False, "features.view_image": False, "features.multi_agent": False, "project_doc_max_bytes": 0, "developer_instructions": rules,
               "mcp_servers.ararya.command": server[0], "mcp_servers.ararya.args": server[1:], "mcp_servers.ararya.default_tools_approval_mode": "approve", "mcp_servers.ararya.tool_timeout_sec": 120}
        put.update({f"mcp_servers.ararya.env.{k}": v for k, v in surroundings().items()})
        for k in ("model", "model_reasoning_effort", "model_provider"):
            if isinstance(mine.get(k), str): put[k] = mine[k]
        p = mine.get("model_providers", {}).get(mine.get("model_provider"), {})
        put.update({f"model_providers.{mine.get('model_provider')}.{k}": v for k, v in p.items() if isinstance(v, (str, bool, int))})
        c = [x for k, v in put.items() for x in ("-c", f"{k}={json.dumps(v)}")]
        return [s.path(), "exec", *(["resume"] if session else []), "--json", "--skip-git-repo-check", "--ignore-user-config", *c, *([session] if session else []), "-"], {}, q
    def read(s, d):
        if d.get("type") == "thread.started": yield "session", d.get("thread_id", "")
        i = d.get("item") or {}
        if d.get("type") == "item.completed" and i.get("type") == "agent_message": yield "part", ""; yield "text", i.get("text", "")
        if i.get("type") in ("command_execution", "file_change", "web_search"): yield "tool", i["type"]
        if d.get("type") == "turn.completed": u = d.get("usage") or {}; yield used(u.get("input_tokens"), u.get("output_tokens"))
        if d.get("type") == "turn.failed": yield "error", (d.get("error") or {}).get("message", "")

class GeminiCli(Agent):
    id, name, bin, site, to = "gemini-cli", "Gemini CLI", "gemini", "https://github.com/google-gemini/gemini-cli", "Google"
    own, keys = "GEMINI_CLI_HOME", ("GEMINI_API_KEY", "GOOGLE_API_KEY")
    limits = "Gemini CLI shows limits only in its own window, with /stats model."
    def look(s, env, room):
        d = Path(env.get("GEMINI_CLI_HOME") or HOME) / ".gemini"
        def file(n):
            try: return load((d / n).read_text(), {})
            except OSError: return {}
        kind = ((file("settings.json").get("security") or {}).get("auth") or {}).get("selectedType", "")
        return {"in": bool(kind), "who": file("google_accounts.json").get("active") or "" if kind.startswith("oauth") else "", "plan": "API key" if kind == "gemini-api-key" else "Google account" if kind.startswith("oauth") else kind}
    def command(s, rules, server, q, session, model, room, env):
        conf = {"tools": {"core": ["mcp_ararya_*"]}, "mcp": {"allowed": ["ararya"]}, "context": {"fileName": ["ARARYA-NONE.md"]}, "mcpServers": {"ararya": {"command": server[0], "args": server[1:], "env": surroundings(), "trust": True, "timeout": 120000}}}
        # as the settings of the folder it runs in; those go over your own
        (room / ".gemini").mkdir(exist_ok=True); (room / ".gemini/settings.json").write_text(json.dumps(conf)); (room / "rules.md").write_text(rules)
        more = {"GEMINI_SYSTEM_MD": str(room / "rules.md"), "GEMINI_CLI_TRUST_WORKSPACE": "true"}
        return [s.path(), "--output-format", "stream-json", *(["--resume", session] if session else []), "--prompt=" + q], more, ""
    def read(s, d):
        if d.get("type") == "init": yield "session", d.get("session_id", "")
        if d.get("type") == "message" and d.get("role") == "assistant": yield "text", d.get("content", "")
        if d.get("type") == "tool_use": yield "tool", d.get("tool_name", "")
        if d.get("type") == "result": u = d.get("stats") or {}; yield used(u.get("input_tokens"), u.get("output_tokens"))
        if d.get("type") == "error" and d.get("severity") == "error": yield "error", d.get("message", "")
        if d.get("type") == "result" and d.get("status") == "error": yield "error", (d.get("error") or {}).get("message", "")

AGENTS = {a.id: a for a in (Claude(), OpenCode(), Codex(), GeminiCli())}
SIGN_IN = re.compile(r"(?i)not logged in|log ?in|sign ?in|api[ _-]?key|unauthori[sz]ed|authenticat|\b401\b|credential|no (provider|model)s?\b")
LIMIT = re.compile(r"(?i)(rate|usage|session|weekly|spend|daily|request)[ _-]?limit|limit (is )?reached|hit your|quota|\b429\b|exhausted|too many requests|out of credits")
