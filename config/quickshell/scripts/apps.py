"""The Ararya apps for an AI (used by assist.py): what each of them shows, and the few things it may ask to do.

Reading never changes anything. An action is one of ACTS and nothing else: it is checked here, and it only runs after a person said yes, with a button in
the assistant or in a notification. Nothing in the list deletes anything; for that there are the windows."""
import json, os, re, subprocess, sys, tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
class No(Exception): pass


def script(name, *a, t=45):
    try: r = subprocess.run([sys.executable, "-I", str(HERE / name), *a], capture_output=True, text=True, timeout=t, stdin=subprocess.DEVNULL)
    except subprocess.TimeoutExpired: raise No("It gave no answer in time.")
    try: d = json.loads(r.stdout)
    except ValueError: raise No("No answer: " + (r.stderr or r.stdout)[-300:])
    if isinstance(d, dict) and d.get("error"): raise No(str(d["error"])[:300])
    return d
def shell(*a):
    try: r = subprocess.run(["qs", "ipc", "call", *a], capture_output=True, text=True, timeout=5, stdin=subprocess.DEVNULL)
    except (OSError, subprocess.TimeoutExpired): return ""
    return r.stdout.strip() if not r.returncode else ""
def some(d, *keys): return {k: d[k] for k in keys if k in d}
def big(n): return f"{n / 1e9:.1f} GB" if n >= 1e9 else f"{n / 1e6:.0f} MB"


# ---- reading
def games():
    d = script("game.py", "state")
    return some(d, "found", "running", "default") | {"games": [some(g, "id", "name", "from", "tool", "minutes", "running") | {"size": big(g.get("size") or 0)} for g in d["games"]], "tools": [t["title"] for t in d["tools"]], "installed": d["have"], "consoles": [some(c, "id", "name", "emulator") for c in d["consoles"]]}
def machines():
    d = script("emu.py", "list"); return {"machines": [{k: v for k, v in m.items() if isinstance(v, (str, int, float, bool))} for m in d["machines"]], "missing_packages": d["missing"], "kvm": d["kvm"], "graphics_card": some(d["card"], "name", "state", "why")}
def ran():
    d = script("runner.py", "list"); return some(d, "lacks", "phones", "default") | {"programs": [some(p, "id", "name", "kind", "layer", "machine", "installed", "missing") for p in d["programs"]]}
def disks():
    d = script("disks.py", "list"); return [some(x, "path", "name", "table", "bus", "removable") | {"size": big(x["size"] * 512), "parts": [{k: v for k, v in p.items() if k not in ("uuid", "partuuid", "serial")} for p in x["parts"]]} for x in d["disks"]]
def junk(): return [some(x, "name", "what", "short", "used", "back") | {"size": big(x["size"])} for x in script("clean.py", "list")]
def space():
    d = script("sweep.py", "list"); return {"free": big(d["free"]), "total": big(d["total"]), "can_go": [some(i, "name", "what", "short", "safe", "used") | {"size": big(i["size"])} for i in d["items"]]}
def updates():
    d = script("updates.py", t=120); return some(d, "error", "restart", "version", "download") | {"updates": [some(u, "name", "old", "new", "from", "to") if isinstance(u, dict) else u for u in d["updates"]][:150], "news": [n.get("title", "") if isinstance(n, dict) else n for n in d["news"]][:5]}
def backup():
    d = script("backup.py", "state"); return some(d, "restic", "set", "last", "size") | {"backups": len(d["items"])}
def looks(): return {"theme": shell("theme", "get"), "night_light": shell("night", "get"), "wallpaper": Path(shell("wallpaper", "get") or "-").name, "displays": shell("displays", "get"), "unread_notifications": shell("notifs", "unread")}
def shop(): return [some(a, "key", "name", "version", "needed") | {"size": big(a["size"])} for a in script("store.py", "mine")["apps"] if a["window"]]
def find(words):
    """For the assistant: apps that could be installed."""
    try: r = subprocess.run([sys.executable, "-I", str(HERE / "store.py"), "search", "--", str(words)[:80]], capture_output=True, text=True, timeout=45, stdin=subprocess.DEVNULL); d = json.loads(r.stdout.splitlines()[-1])
    except (ValueError, IndexError, subprocess.TimeoutExpired): return "No answer."
    return json.dumps({"hint": d["hint"], "not_reached": d["trouble"], "apps": [some(a, "name", "note", "key") | {"installed": a["here"]} for a in d["apps"][:15]]}, ensure_ascii=False)
READS = {"store": shop, "game": games, "emulator": machines, "runner": ran, "disks": disks, "phone": lambda: [some(p, "id", "name", "type", "paired", "near", "battery", "charging") for p in script("phone.py", "list")["list"]],
    "fonts": lambda: script("fonts.py", "defaults"), "backup": backup, "restore": lambda: script("restore.py", "list"), "clean_up": junk, "disk_space": space, "open_ports": lambda: [some(s, "port", "app", "cmd", "project", "open") for s in script("dev.py", "servers")["servers"]],
    "updates": updates, "look": looks}
def read(name):
    if name not in READS: return "There is no such app. There is: " + ", ".join(READS)
    try: return json.dumps(READS[name](), ensure_ascii=False)[:12000]
    except No as e: return str(e)


# ---- doing
WINDOWS = ["settings", "store", "updates", "monitor", "disks", "fonts", "game", "emulator", "runner", "assist", "dev", "backup", "phone", "arcade", "hub"]
KITS = ["", "react", "vue", "svelte", "livewire", "wordpress", "symfony", "statamic", "drupal", "codeigniter", "cakephp", "yii", "slim", "php", "vite", "next", "nuxt", "astro"]
HELPERS = {"vite": "Vite", "queue": "the queue", "schedule": "the schedule", "reverb": "Reverb", "dumps": "the dump viewer", "app": "the app"}
SERVICES = ["mariadb", "postgresql", "valkey", "meilisearch", "memcached", "rabbitmq", "mongodb", "typesense", "minio", "mail"]
def one(v, of, what):
    if v not in of: raise No(f"{what} must be one of: " + ", ".join(x or "(empty)" for x in of))
    return v
def site(n):
    if not re.fullmatch(r"[a-z0-9][a-z0-9-]{0,60}", n): raise No("Name a site from the tool dev")
    return n
def word(n, what="the name"):
    if not re.fullmatch(r"[\w][\w .:+@-]{0,79}", n): raise No(f"This cannot be used as {what}")
    return n
def web(*a): return [sys.executable, "-I", str(HERE / "web.py"), *a]
def py(f, *a): return [sys.executable, "-I", str(HERE / f), *a]
def ipc(*a): return ["qs", "ipc", "call", *a]
def new_site(n, v):
    n = word(n); kit, _, db = v.partition(","); kit = one(kit.strip().replace("laravel", ""), KITS, "The kit"); db = one(db.strip() or "sqlite", ["sqlite", "mariadb", "postgresql"], "The database")
    return f"Make a new site {n}" + (f" with {kit}" if kit else " with Laravel"), web("new", n, *(["--kit", kit] if kit else []), "--db", db)
def onoff(v): return one(v or "on", ["on", "off"], "The value") == "on"
def helper(n, v):
    w, _, s = v.partition(" "); on = onoff(s.strip()); one(w, list(HELPERS), "The helper"); return f"{'Start' if on else 'Stop'} {HELPERS[w]} of {site(n)}", web("run" if on else "halt", n, w)
def share(n, v):
    on = onoff(v); return (f"Put {site(n)} on the internet. Anyone with the link can open it until you stop it" if on else f"Take {site(n)} off the internet"), web("run" if on else "halt", n, "share")
def minutes(v):
    if not re.fullmatch(r"\d{1,3}", v): raise No("Give the minutes as a number")
    return v
def source(n):
    m = re.fullmatch(r"(arch|flatpak):([A-Za-z0-9_@+][\w@.+-]{0,120})", n)
    if not m: raise No("Name it as arch:PACKAGE or flatpak:ID")
    return m[1], m[2]
ACTS = {   # id: what it is, for the AI; then (name, value) -> what the person reads, and the command
    "site_new": ("Ararya Dev: a new site. name: its name; value: 'KIT,DATABASE', kit empty for plain Laravel or one of " + " ".join(KITS[1:]) + "; database sqlite, mariadb or postgresql", new_site),
    "site_start": ("starts a site. name", lambda n, v: (f"Start the site {site(n)}", web("start", n))),
    "site_stop": ("stops a site. name", lambda n, v: (f"Stop the site {site(n)}", web("stop", n))),
    "site_helper": ("name: site; value: 'vite|queue|schedule|reverb|dumps|app on|off'", helper),
    "site_https": ("name: site; value: on or off", lambda n, v: (f"Turn HTTPS {'on' if onoff(v) else 'off'} for {site(n)}", web("secure" if onoff(v) else "unsecure", n))),
    "site_php": ("name: site; value: a PHP version that is installed, such as 8.5", lambda n, v: (f"Use PHP {word(v, 'a version')} for {site(n)}", web("php", v, n))),
    "site_share": ("a public link through Cloudflare. name: site; value: on or off", share),
    "dev_on": ("starts the web server and services", lambda n, v: ("Start the web server and services", web("start"))),
    "dev_off": ("stops all sites and services", lambda n, v: ("Stop all sites and services", web("stop"))),
    "service_start": ("name: " + " ".join(SERVICES), lambda n, v: (f"Start {one(n, SERVICES, 'The service')}", web("service", "start", n))),
    "service_stop": ("name, as above", lambda n, v: (f"Stop {one(n, SERVICES, 'The service')}", web("service", "stop", n))),
    "database_new": ("name; value: mariadb or postgresql", lambda n, v: (f"Make the database {word(n)} in {one(v or 'mariadb', SERVICES[:2], 'The value')}", web("db", "create", n, "--on", v or "mariadb"))),
    "database_backup": ("name; value: mariadb or postgresql", lambda n, v: (f"Back up the database {word(n)}", web("db", "backup", n, "--on", one(v or "mariadb", SERVICES[:2], "The value")))),
    "game_play": ("name: the id from app game", lambda n, v: (f"Start the game {word(n)}", py("game.py", "play", n))),
    "machine_start": ("Ararya Emulator. name", lambda n, v: (f"Start the machine {word(n)}", py("emu.py", "start", n))),
    "machine_stop": ("asks it to shut down. name", lambda n, v: (f"Shut down the machine {word(n)}", py("emu.py", "stop", n))),
    "machine_pause": ("name", lambda n, v: (f"Pause the machine {word(n)}", py("emu.py", "pause", n))),
    "machine_resume": ("name", lambda n, v: (f"Go on with the machine {word(n)}", py("emu.py", "resume", n))),
    "program_open": ("Ararya Runner: a Windows program or Android app that was opened before. name: the id from app runner", lambda n, v: (f"Open the program {word(n)}", py("runner.py", "start", n))),
    "phone_ring": ("makes a phone ring to find it. name: the id from app phone", lambda n, v: ("Make your phone ring", py("phone.py", "ring", word(n)))),
    "app_install": ("Ararya Store. name: arch:PACKAGE or flatpak:ID, as in the key of find_app. Prefer arch. The AUR is not possible here: open the store for it", lambda n, v: (f"Install {source(n)[1]} from {'Arch' if source(n)[0] == 'arch' else 'Flathub'}", py("store.py", "bring", *source(n)))),
    "font_get": ("installs a family from Google Fonts. name", lambda n, v: (f"Install the font {word(n)} from Google Fonts", py("fonts.py", "get", n))),
    "font_use": ("name: an installed family; value: sans, serif or mono", lambda n, v: (f"Use {word(n)} as the {one(v, ['sans', 'serif', 'mono'], 'The value')} font", py("fonts.py", "default", v, n))),
    "backup_now": ("starts a backup", lambda n, v: ("Start a backup now", ipc("backup", "run"))),
    "theme": ("name: wallpaper, or the id of a palette", lambda n, v: (f"Change the colors to {word(n)}", ipc("theme", "set", n))),
    "night_light": ("on when it is off, and the other way round", lambda n, v: ("Switch the night light", ipc("night", "toggle"))),
    "focus": ("Ararya Arcade. value: minutes, 0 stops it", lambda n, v: (f"Focus for {minutes(v)} minutes" if v != "0" else "Stop the focus timer", ipc("arcade", "focus", minutes(v)))),
}
def plan(action, name="", value=""):
    """What it would do, in words, and the command. Raises No for anything that is not on the list."""
    if action not in ACTS: raise No("There is no such action. There is: " + ", ".join(ACTS))
    return ACTS[action][1](str(name).strip(), str(value).strip())
def do(action, name="", value="", wait=50):
    """Runs it. Returns (worked, what it said); a long one goes on in the background."""
    _, a = plan(action, name, value)
    with tempfile.TemporaryFile("w+") as f:
        try: p = subprocess.Popen(a, stdin=subprocess.DEVNULL, stdout=f, stderr=subprocess.STDOUT, start_new_session=True)
        except OSError as e: return False, f"{a[0]} could not be started: {e.strerror}"
        try: code = p.wait(wait)
        except subprocess.TimeoutExpired: return True, "It takes longer and goes on in the background. Look again in a while."
        f.seek(0); said = f.read().strip()
    last = said.splitlines()[-1] if said else ""
    try: d = json.loads(last)
    except ValueError: d = {}
    if isinstance(d, dict) and d.get("error"): return False, str(d["error"])[:600]
    return code == 0, ("Done." + (f" Address: {d['url']}" if isinstance(d, dict) and d.get("url") else "") if code == 0 else said[-600:] or f"It ended with code {code}")
