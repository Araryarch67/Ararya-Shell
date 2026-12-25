"""The assistant with a coding agent you already use: Claude Code, OpenCode, Codex or Gemini CLI. Used by assist.py.

Each one runs with its own tools switched off: no shell, no files, no web. All it gets are the tools of assist.py, through
MCP (assist.py mcp), so it reads the same things with the same private parts taken out, and a command is still only a button."""
import json, os, re, shutil, tomllib
from pathlib import Path

HOME = Path.home()
CONF = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
BINS = [HOME / p for p in (".local/bin", ".claude/local", ".opencode/bin", ".bun/bin", ".npm-global/bin", ".local/share/pnpm", ".cargo/bin")]
# what the tools need to look at this session; some agents start MCP servers with almost nothing
NEED = ("HOME", "PATH", "USER", "LANG", "XDG_RUNTIME_DIR", "XDG_CONFIG_HOME", "XDG_STATE_HOME", "XDG_DATA_HOME", "XDG_CURRENT_DESKTOP", "XDG_SESSION_TYPE", "DBUS_SESSION_BUS_ADDRESS", "WAYLAND_DISPLAY", "HYPRLAND_INSTANCE_SIGNATURE")

def find(name): return shutil.which(name) or next((str(b / name) for b in BINS if os.access(b / name, os.X_OK) and (b / name).is_file()), "")
def surroundings(): return {k: os.environ[k] for k in NEED if os.environ.get(k)}

class Agent:
    """command() gives the arguments, extra environment and what goes in on stdin; read() turns a line it prints into (kind, value)."""
    models = [{"id": "", "name": "Its own default"}]
    login = []                     # what to open in a terminal to sign in
    def path(s): return find(s.bin)
    def list(s, sh): return s.models

class Claude(Agent):
    id, name, bin, site, to = "claude", "Claude Code", "claude", "https://code.claude.com/docs/en/setup", "Anthropic"
    models = Agent.models + [{"id": m, "name": m.title()} for m in ("fable", "opus", "sonnet", "haiku")]
    def command(s, rules, server, q, session, model, room):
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
        if d.get("type") == "result" and d.get("is_error"): yield "error", d.get("result") or " ".join(map(str, d.get("errors") or [])) or d.get("subtype", "")

class OpenCode(Agent):
    id, name, bin, site, to = "opencode", "OpenCode", "opencode", "https://opencode.ai/docs", "the provider chosen in OpenCode"
    login = ["auth", "login"]
    def list(s, sh): return Agent.models + [{"id": m, "name": m.split("/", 1)[1]} for m in sh(s.path(), "models", t=20).split() if re.fullmatch(r"[\w.@:-]+/[\w./@:-]+", m)][:300]
    def command(s, rules, server, q, session, model, room):
        only = [{"action": "*", "resource": "*", "effect": "deny"}, {"action": "ararya_*", "resource": "*", "effect": "allow"}]
        conf = {"default_agent": "ararya", "permissions": only, "agents": {"ararya": {"description": "Ararya Assistant", "mode": "primary", "system": rules, "permissions": only}},
                "mcp": {"servers": {"ararya": {"type": "local", "command": server, "environment": surroundings(), "codemode": False}}}}
        a = [s.path(), "run", "--standalone", "--format", "json", "--agent", "ararya", "--title", "Ararya Assistant"]
        return a + (["--model", model] if model else []) + (["--session", session] if session else []) + ["--", q], {"OPENCODE_CONFIG_CONTENT": json.dumps(conf)}, ""
    def read(s, d):
        if d.get("sessionID"): yield "session", d["sessionID"]
        if d.get("type") == "text": yield "part", ""; yield "text", d.get("part", {}).get("text", "")
        if d.get("type") == "tool_use": yield "tool", d.get("part", {}).get("tool", "")
        if d.get("type") == "error": e = d.get("error") or {}; yield "error", e.get("message") or (e.get("data") or {}).get("message") or json.dumps(e)

class Codex(Agent):
    id, name, bin, site, to = "codex", "Codex", "codex", "https://developers.openai.com/codex/cli", "OpenAI"
    login = ["login"]
    def command(s, rules, server, q, session, model, room):
        # its config is left out, because it can add tools; only the model and where it comes from are taken over
        try: mine = tomllib.loads((Path(os.environ.get("CODEX_HOME") or HOME / ".codex") / "config.toml").read_text())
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
        if d.get("type") == "turn.failed": yield "error", (d.get("error") or {}).get("message", "")

class GeminiCli(Agent):
    id, name, bin, site, to = "gemini-cli", "Gemini CLI", "gemini", "https://github.com/google-gemini/gemini-cli", "Google"
    def command(s, rules, server, q, session, model, room):
        conf = {"tools": {"core": ["mcp_ararya_*"]}, "mcp": {"allowed": ["ararya"]}, "context": {"fileName": ["ARARYA-NONE.md"]}, "mcpServers": {"ararya": {"command": server[0], "args": server[1:], "env": surroundings(), "trust": True, "timeout": 120000}}}
        # as the settings of the folder it runs in; those go over your own
        (room / ".gemini").mkdir(exist_ok=True); (room / ".gemini/settings.json").write_text(json.dumps(conf)); (room / "rules.md").write_text(rules)
        env = {"GEMINI_SYSTEM_MD": str(room / "rules.md"), "GEMINI_CLI_TRUST_WORKSPACE": "true"}
        return [s.path(), "--output-format", "stream-json", *(["--resume", session] if session else []), "--prompt=" + q], env, ""
    def read(s, d):
        if d.get("type") == "init": yield "session", d.get("session_id", "")
        if d.get("type") == "message" and d.get("role") == "assistant": yield "text", d.get("content", "")
        if d.get("type") == "tool_use": yield "tool", d.get("tool_name", "")
        if d.get("type") == "error" and d.get("severity") == "error": yield "error", d.get("message", "")
        if d.get("type") == "result" and d.get("status") == "error": yield "error", (d.get("error") or {}).get("message", "")

AGENTS = {a.id: a for a in (Claude(), OpenCode(), Codex(), GeminiCli())}
SIGN_IN = re.compile(r"(?i)not logged in|log ?in|sign ?in|api[ _-]?key|unauthori[sz]ed|authenticat|\b401\b|credential|no (provider|model)s?\b")
