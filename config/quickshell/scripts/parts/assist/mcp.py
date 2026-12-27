"""The tools for other agents, over MCP."""
import json, re, shutil, sys
import apps
from . import cards, machine, rulebook, toolbox, window
from .base import HERE, sh, text

def small(s):
    return {k: v.lower() if k == "type" else {a: small(b) for a, b in v.items()} if k == "properties" else v for k, v in s.items()}

def mcp(to=""):
    window.wire = to; caller = "A coding agent"
    if not to:       # no window: words instead of buttons
        toolbox.TOOLS["propose_command"] = (lambda command, why: f"There is no window with buttons here. Show the person this command and what it does, and let them decide: {command}" + (" Warn them: it can delete things or is hard to undo." if cards.RISK.search(command) else ""), None)
        def repair(id, why=""):
            if not cards.CARDS: machine.check_up()
            r = cards.CARDS.get(id); return f"The person can press \"{r['fix']}\" in Ararya Shell Settings, Check-up, at \"{r['name']}\"." if r and r["fix"] else "There is no such repair. Use an id from check_up."
        toolbox.TOOLS["propose_repair"] = (repair, None)
        def ask_first(title, *what):
            """The shell asks, not the agent: an agent that is set to allow everything still cannot do this alone."""
            safe = lambda s: s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
            if not shutil.which("notify-send"): return "Not done: the person could not be asked."
            said = sh("notify-send", "-a", "Ararya Assistant", "-u", "critical", "-t", "50000", "-A", "yes=Allow", "-A", "no=Not now", f"{caller} asks", safe(title), t=50)
            if said.strip() != "yes": return "Not done. The person did not allow it" + (", or did not see it in time." if said.strip() != "no" else ".")
            good, r = apps.do(*what); return ("Done. " if good and not r.startswith("Done") else "" if good else "It did not work: ") + r
        toolbox.allow = ask_first
    for l in sys.stdin:
        try: m = json.loads(l)
        except ValueError: continue
        if "id" not in m or "method" not in m: continue
        what, p, r = m["method"], m.get("params") or {}, None
        if what == "initialize":
            asked = p.get("protocolVersion", ""); caller = (re.sub(r"[^\w .-]", "", str((p.get("clientInfo") or {}).get("title") or (p.get("clientInfo") or {}).get("name") or ""))[:40].strip() or caller)
            r = {"protocolVersion": asked if asked in ("2024-11-05", "2025-03-26", "2025-06-18", "2025-11-25") else "2025-06-18", "capabilities": {"tools": {}}, "serverInfo": {"name": "ararya", "version": text(HERE.parent / "VERSION").strip() or "1"}, "instructions": rulebook.RULEBOOK}
        elif what == "ping": r = {}
        elif what == "tools/list": r = {"tools": [{"name": d["name"], "description": d["description"], "inputSchema": small(d.get("parameters") or {"type": "OBJECT", "properties": {}}), "annotations": {"readOnlyHint": d["name"] != "act", "destructiveHint": False, "openWorldHint": False}} for d in toolbox.ASKS]}
        elif what == "tools/call":
            name, args = p.get("name", ""), p.get("arguments") or {}; step = toolbox.TOOLS.get(name, (None, None))[1]
            if window.wire and step: window.tell_window(doing=step(args))
            said = toolbox.one_tool(name, args); r = {"content": [{"type": "text", "text": said}]}
            if window.wire and step: window.tell_window(step=step(args), sent=said)
        print(json.dumps({"jsonrpc": "2.0", "id": m["id"], **({"result": r} if r is not None else {"error": {"code": -32601, "message": "Method not found"}})}), flush=True)
