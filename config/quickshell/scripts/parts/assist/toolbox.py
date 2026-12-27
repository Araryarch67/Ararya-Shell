"""The tools an AI gets, with the words that describe them."""
import json, re, subprocess, sys, time
import apps
from . import cards, machine, private, window
from .base import HERE, MOST, sh

def tool(name, note, step, f, /, **args):
    TOOLS[name] = (f, step)
    need = [k for k, v in args.items() if not v.get("description", "").startswith("Optional")]
    d = {"name": name, "description": note}
    if args: d["parameters"] = {"type": "OBJECT", "properties": args, **({"required": need} if need else {})}
    ASKS.append(d)

TOOLS, ASKS = {}, []
S_ = lambda d, **k: {"type": "STRING", "description": d, **k}
tool("check_up", "Runs the 36 checks of Ararya Shell for common problems (screen sharing, sleep, NVIDIA, sound, passwords, disk, packages). Each has an id for propose_repair. A good first step.", lambda a: "Ran the check-up", machine.check_up)
tool("look", "Reads the present state of one part of the computer.", lambda a: "Looked at " + a.get("area", "").replace("_", " "), machine.look, area=S_("Which part", enum=list(machine.AREAS)))
tool("logs", "Reads the last lines of a log.", lambda a: "Read the log of " + (a.get("unit") or {"shell": "Ararya Shell", "hyprland": "Hyprland", "user": "your session", "previous_start": "the previous start"}.get(a.get("source"), "the " + a.get("source", ""))), machine.logs,
    source=S_("shell is Ararya Shell itself (Quickshell); packages is pacman.log; unit needs a unit name", enum=["shell", "hyprland", "system", "user", "kernel", "previous_start", "crashes", "packages", "unit"]), unit=S_("Optional. Name of a systemd unit"), find=S_("Optional. Only lines with this text"), minutes={"type": "INTEGER", "description": "Optional. Only the last so many minutes"})
tool("read_config", "Reads a configuration file, or lists a folder. Hyprland is at ~/.config/hypr (Lua, hyprland.lua loads the files in parts/), the shell at ~/.config/quickshell (settings.json holds what was set in Settings).", lambda a: "Read " + a.get("path", ""), machine.read_config, path=S_("Path"), find=S_("Optional. Only lines around this text"), start={"type": "INTEGER", "description": "Optional. First line"})
tool("packages", "Versions of installed packages.", lambda a: f"Looked for packages named {a.get('find', '')}", machine.packages, find=S_("A part of the name"))

def dev(what="sites", site=""):
    a = {"sites": ["state"], "log": ["log", site], "mail": ["mail"], "output": ["said", site, "app"]}.get(what)
    if not a or what in ("log", "output") and not re.fullmatch(r"[a-z0-9-]{1,60}", site): return "Name a site from what=sites first."
    r = subprocess.run([sys.executable, "-I", str(HERE / "web.py"), *a], capture_output=True, text=True, timeout=40, stdin=subprocess.DEVNULL)
    try: d = json.loads(r.stdout)
    except ValueError: return "No answer: " + r.stderr[-300:]
    if what == "sites" and "sites" in d:
        d = {"web_server_on": d["on"], "missing_packages": d["need"], "php": d["php"], "sites": [{k: x[k] for k in ("name", "url", "kind", "version", "short", "php", "server", "off", "running", "db", "dbname", "ready")} for x in d["sites"]], "services": [{k: x[k] for k in ("id", "on", "have", "port")} for x in d["services"]]}
    return json.dumps(d, ensure_ascii=False)[:12000]

tool("dev", "Ararya Dev, the local web server for Laravel, PHP and other projects: sites with their addresses, services and databases, the Laravel log of a site, caught mail. To change something use act; what act does not have, propose as a command (ararya dev help lists them).", lambda a: "Looked at Ararya Dev", dev,
    what=S_("sites, log (newest errors of a Laravel site), output (of an app that is not PHP) or mail", enum=["sites", "log", "output", "mail"]), site=S_("Optional. Name of the site, for log and output"))
tool("app", "What the other Ararya apps show: installed apps (store), games, virtual machines, disks, phone, fonts, backups, snapshots, build folders that can be cleaned up, programs that listen on a port, updates, and the look of the desktop.", lambda a: "Looked at Ararya " + a.get("name", "").replace("_", " ").capitalize(), apps.read, name=S_("Which app", enum=list(apps.READS)))
tool("find_app", "Looks for apps that can be installed, in Arch, Flathub and the AUR: by name, or by what they are for. To install one use act with app_install.", lambda a: f"Looked for {a.get('words', 'an app')} in Ararya Store", apps.find, words=S_("A name, or what it is for, in English"))
tool("open", "Opens the window of an Ararya app for the person.", lambda a: "Opened Ararya " + a.get("name", "").capitalize(), lambda name: "Opened." if name in apps.WINDOWS and not sh("qs", "ipc", "call", "hub", "open", name, t=5) else "That window could not be opened.", name=S_("Which one", enum=apps.WINDOWS))
allow = None         # in an MCP server without a window: asks the person

def act(action, name="", value=""):
    try: title = apps.plan(action, name, value)[0]
    except apps.No as e: return str(e)
    if allow: return allow(title, action, name, value)
    cards.count += 1; window.show({"kind": "act", "id": f"{int(time.time())}-{cards.count}", "title": title, "note": "", "word": "Do it", "act": [action, str(name), str(value)]})
    return "Shown as a button. The person decides, and you hear what came of it. Stop here and wait for that."

tool("act", "Does something in an Ararya app, after the person agreed. One at a time. The actions: " + "; ".join(f"{k}: {v[0]}" for k, v in apps.ACTS.items()) + ".", None, act, action=S_("The action", enum=list(apps.ACTS)), name=S_("Optional. What it is about, see the action"), value=S_("Optional. See the action"))
tool("propose_repair", "Offers one of the repairs of check_up as a button.", None, cards.propose_repair, id=S_("Repair id"), why=S_("One short sentence: what it does"))
tool("propose_command", "Offers one shell command with a button that runs it in a terminal. One step at a time, the least drastic first, with a full command and no placeholders.", None, cards.propose_command, command=S_("The command"), why=S_("One short sentence: what it does"))

def one_tool(name, args):
    """What a tool says, as it may leave this computer."""
    f = TOOLS.get(name, (None, None))[0]
    try: r = f(**args) if f else "There is no such tool."
    except TypeError: r = "Wrong arguments."
    except Exception as e: r = "Failed: " + str(e)[:200]
    r = private.hide(r or "(nothing)")
    return r if len(r) <= MOST else r[:MOST // 3] + "\n[...]\n" + r[-MOST * 2 // 3:]
