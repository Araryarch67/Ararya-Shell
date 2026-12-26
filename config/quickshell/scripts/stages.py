#!/usr/bin/env python3
"""Stages: which apps are open on which workspace (JSON).
  stages.py list | save NAME | open NAME | delete NAME
Kept in ~/.local/state/ararya/stages.json. Opening moves what is already there and starts what is missing; it closes nothing."""
import json, os, re, shlex, subprocess, sys, time
from pathlib import Path

HOME = Path.home()
FILE = Path(os.environ.get("XDG_STATE_HOME") or HOME / ".local/state") / "ararya/stages.json"
TERMS = {"kitty": ["-d"], "foot": ["-D"], "footclient": ["-D"], "alacritty": ["--working-directory"], "com.mitchellh.ghostty": ["--working-directory="], "org.wezfurlong.wezterm": ["start", "--cwd"]}
# only these are started again inside a terminal: a command that was running may do harm the second time
AGAIN = {"nvim", "vim", "vi", "hx", "nano", "htop", "btop", "lazygit", "yazi", "cava"}


def hypr(*a): return subprocess.run(["hyprctl", *a], capture_output=True, text=True, timeout=5).stdout
def clients(): return [c for c in json.loads(hypr("clients", "-j")) if c.get("mapped", True) and c["class"] and c["class"] != "org.quickshell" and c["workspace"].get("id", -1) > 0]
def do(code): hypr("eval", f"hl.dispatch({code})")
def lua(s): return json.dumps(str(s), ensure_ascii=False)
def load():
    try: return json.loads(FILE.read_text())
    except OSError: return []
    except ValueError: FILE.replace(FILE.with_suffix(".damaged")); return []         # kept, so nothing is written over it
def store(d):
    FILE.parent.mkdir(parents=True, exist_ok=True)
    new = FILE.with_suffix(".new")
    with open(os.open(new, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as f: json.dump(d, f, indent=1)
    new.replace(FILE)


def entries():
    """Desktop files by the names a window can have."""
    out = {}
    dirs = [os.environ.get("XDG_DATA_HOME") or HOME / ".local/share", *(os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":"), HOME / ".local/share/flatpak/exports/share", "/var/lib/flatpak/exports/share"]
    for d in dirs:
        for f in sorted(Path(d, "applications").glob("**/*.desktop")):
            try: text = f.read_text(errors="replace")
            except OSError: continue
            main = re.split(r"^\[(?!Desktop Entry\])", text, maxsplit=1, flags=re.M)[0]
            get = lambda k: (re.search(rf"^{k}=(.*)$", main, re.M) or [0, ""])[1].strip()
            if not get("Exec") or get("Hidden") == "true": continue
            try: cmd = [a for a in shlex.split(get("Exec")) if not re.fullmatch(r"%[a-zA-Z]", a) and not a.startswith("@@")]
            except ValueError: continue
            e = {"name": get("Name"), "icon": get("Icon"), "cmd": cmd}
            for k in (get("StartupWMClass"), f.stem, f.stem.split(".")[-1]):
                if k: out.setdefault(k.lower(), e)
    return out


def args(pid): return [a for a in Path(f"/proc/{pid}/cmdline").read_bytes().decode(errors="replace").split("\0") if a]


def inside(pid):
    """Folder and app of the shell in a terminal."""
    try: kids = [int(k) for t in Path(f"/proc/{pid}/task").iterdir() for k in (t / "children").read_text().split()]
    except OSError: kids = []
    for k in kids:
        try:
            f = Path(f"/proc/{k}/stat").read_text().rsplit(")", 1)[1].split()
            if f[4] == "0": continue                    # no terminal
            cwd, front = os.readlink(f"/proc/{k}/cwd"), int(f[5])
            a = args(front) if front > 0 else []
            if a and os.path.basename(a[0]) in AGAIN: return os.readlink(f"/proc/{front}/cwd"), a
            return cwd, []
        except (OSError, ValueError): continue
    return str(HOME), []


def describe(c, apps):
    known = apps.get(c["class"].lower()) or apps.get(c.get("initialClass", "").lower())
    out = {"class": c["class"], "name": known["name"] if known else c["class"], "icon": known["icon"] if known else "", "ws": c["workspace"]["id"], "floating": c["floating"]}
    if c["floating"]: out |= {"at": c["at"], "size": c["size"]}
    if c["class"] in TERMS:
        cwd, run = inside(c["pid"])
        flag = TERMS[c["class"]]
        base = known["cmd"][:1] if known else [args(c["pid"])[0]]
        out |= {"cwd": cwd, "run": run, "cmd": base + ([flag[0] + cwd] if flag[-1].endswith("=") else [*flag, cwd]) + (["-e"] if run and c["class"] in ("alacritty", "com.mitchellh.ghostty") else []) + run}
    else:
        try: out["cmd"] = known["cmd"] if known else args(c["pid"])
        except OSError: return None
    return out if out["cmd"] else None


def save(name):
    apps = entries()
    found = [d for c in sorted(clients(), key=lambda c: (c["workspace"]["id"], c["at"][0], c["at"][1])) if (d := describe(c, apps))]
    if not found: return {"error": "No windows are open"}
    front = json.loads(hypr("activeworkspace", "-j")).get("id", 1)
    store([{"name": name, "time": int(time.time()), "front": front if front > 0 else 1, "apps": found}] + [s for s in load() if s["name"] != name])
    return {"done": True}


def place(c, a):
    if c["workspace"]["id"] != a["ws"]: do(f'hl.dsp.window.move({{ workspace = {a["ws"]}, follow = false, window = "address:{c["address"]}" }})')
    if a["floating"]:
        w = f'window = "address:{c["address"]}"'
        if not c["floating"]: do(f'hl.dsp.window.float({{ action = "on", {w} }})')
        do(f'hl.dsp.window.resize({{ x = {a["size"][0]}, y = {a["size"][1]}, {w} }})'); do(f'hl.dsp.window.move({{ x = {a["at"][0]}, y = {a["at"][1]}, {w} }})')


def start(name):
    stage = next((s for s in load() if s["name"] == name), None)
    if not stage: return {"error": "This stage is gone"}
    left, todo = clients(), []
    def fits(c, a): return c["class"] == a["class"] and (c["class"] not in TERMS or inside(c["pid"]) == (a["cwd"], a["run"]))
    for near in (True, False):                          # windows that are in place already go first
        for a in stage["apps"]:
            if a.get("ok"): continue
            c = next((c for c in left if fits(c, a) and (not near or c["workspace"]["id"] == a["ws"])), None)
            if c: left.remove(c); a["ok"] = True; place(c, a)
    missing = []
    for a in stage["apps"]:
        if a.get("ok"): continue
        old = {c["address"] for c in clients()}
        cwd = a.get("cwd", str(HOME)); cwd = cwd if os.path.isdir(cwd) else str(HOME)
        do(f'hl.dsp.exec_cmd({lua("cd " + shlex.quote(cwd) + " && exec " + shlex.join(a["cmd"]))}, {{ workspace = "{a["ws"]} silent" }})')
        end = time.monotonic() + 12
        while time.monotonic() < end:
            time.sleep(0.15)
            c = next((c for c in clients() if c["address"] not in old and c["class"] == a["class"]), None)
            if c: place(c, a); break
        else: missing.append(a["name"])
    do(f'hl.dsp.focus({{ workspace = {stage["front"]} }})')
    return {"done": True} | ({"error": "Did not open: " + ", ".join(missing)} if missing else {})


what, name = (sys.argv[1:] + ["", ""])[:2]
if what == "list": print(json.dumps([{**s, "apps": [{k: a[k] for k in ("name", "icon", "ws", "class")} | {"note": (os.path.basename(a["run"][0]) + " in " if a.get("run") else "") + a["cwd"].replace(str(HOME), "~", 1) if "cwd" in a else ""} for a in s["apps"]]} for s in load()]))
elif what == "save" and name: print(json.dumps(save(name)))
elif what == "open" and name: print(json.dumps(start(name)))
elif what == "delete" and name: store([s for s in load() if s["name"] != name]); print('{"done": true}')
else: sys.exit(__doc__)
