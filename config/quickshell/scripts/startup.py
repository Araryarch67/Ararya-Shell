#!/usr/bin/env python3
"""Apps that start when you log in, for Ararya Shell Settings.
  startup.py list | on ID | off ID | remove ID
  startup.py add DESKTOP-ID | command NAME COMMAND
  startup.py run         starts them, once for each login (from services/Startup.qml)
They are .desktop files in ~/.config/autostart, the place every desktop and every app uses. Hyprland does not look there by itself.
What programs put in /etc/xdg/autostart is meant for other desktops (tray icons for Wi-Fi, printers), so those wait until you turn them on."""
import json, os, re, shlex, subprocess, sys
from pathlib import Path

HOME = Path.home(); env = os.environ.get
CONF = Path(env("XDG_CONFIG_HOME") or HOME / ".config") / "autostart"
WIDE = [Path(d) / "autostart" for d in (env("XDG_CONFIG_DIRS") or "/etc/xdg").split(":") if d]
APPS = [Path(d) / "applications" for d in [env("XDG_DATA_HOME") or str(HOME / ".local/share"), *(env("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")] if d]
DESK = set((env("XDG_CURRENT_DESKTOP") or "Hyprland").split(":")) | {"Hyprland"}


def read(p):
    """the [Desktop Entry] part"""
    out, here = {}, False
    try: lines = p.read_text(errors="replace").splitlines()
    except OSError: return out
    for l in lines:
        if l.startswith("["): here = l.strip() == "[Desktop Entry]"
        elif here and "=" in l and not l.startswith("#"): k, v = l.split("=", 1); out.setdefault(k.strip(), v.strip())
    return out


def write(src, to, **put):
    """src with some keys changed; None takes a key out"""
    out, here, left = [], False, dict(put)
    lines = src.read_text(errors="replace").splitlines() if isinstance(src, Path) else src
    def rest(): out.extend(f"{k}={v}" for k, v in left.items() if v is not None); left.clear()
    for l in lines:
        if l.startswith("["):
            if here: rest()
            here = l.strip() == "[Desktop Entry]"
        elif here and "=" in l and (k := l.split("=", 1)[0].strip()) in put:
            if k in left and left[k] is not None: out.append(f"{k}={left[k]}")
            left.pop(k, None); continue
        out.append(l)
    if left: rest()
    to.parent.mkdir(parents=True, exist_ok=True); t = to.with_suffix(".new"); t.write_text("\n".join(out).rstrip() + "\n"); t.replace(to)


def yes(v): return (v or "").lower() == "true"
def split(line):
    """the words of an Exec line, read the way the desktop entry rules say"""
    line = re.sub(r"\\([`$])", r"\1", line.replace("\\\\", "\\"))
    try: return [w.replace("%%", "%") for w in shlex.split(re.sub(r"(?<!%)%[a-zA-Z]", "", line))]
    except ValueError: return []
def words(e):
    w = split(e.get("Exec", ""))
    while w and (os.path.basename(w[0]) == "env" or re.match(r"\w+=", w[0])): w.pop(0)
    return w
def there(e): w = words(e); return bool(w) and (os.path.exists(w[0]) if "/" in w[0] else any(os.access(os.path.join(d, w[0]), os.X_OK) for d in (env("PATH") or "/usr/bin").split(":")))
def managed(): return subprocess.run(["systemctl", "--user", "-q", "is-active", "xdg-desktop-autostart.target"], stderr=subprocess.DEVNULL).returncode == 0      # a session of uwsm does it already
def fits(e):
    only, no = [set(filter(None, e.get(k, "").split(";"))) for k in ("OnlyShowIn", "NotShowIn")]
    return (not only or bool(only & DESK)) and not no & DESK


def every():
    m, out = managed(), []
    wide = {f.name: f for d in reversed(WIDE) if d.is_dir() for f in sorted(d.glob("*.desktop"))}
    mine = {f.name: f for f in sorted(CONF.glob("*.desktop"))} if CONF.is_dir() else {}
    for name in sorted({**wide, **mine}):
        e = read(mine.get(name) or wide[name]); base = read(wide[name]) if name in wide else {}
        if not e.get("Exec"): e = {**base, **e}
        if not e.get("Exec"): continue
        plumbing = yes(e.get("NoDisplay")) or any("phase" in k.lower() for k in e) or not fits(e)
        on = not yes(e.get("Hidden")) and e.get("X-GNOME-Autostart-enabled", "true").lower() != "false" and fits(e) and (name in mine or m)
        if plumbing and name not in mine: continue         # parts of other desktops
        out.append({"id": name, "name": e.get("Name") or name[:-8], "note": e.get("Comment") or "", "icon": e.get("Icon") or "", "exec": e["Exec"], "on": on, "mine": name in mine and name not in wide, "system": name in wide, "missing": not there(e)})
    return sorted(out, key=lambda a: (a["system"], a["name"].lower()))


def running(e):
    """is its program there already, for example because Hyprland started it"""
    w = words(e)
    if not w: return False
    want = os.path.basename(w[0]); me = os.getuid()
    if want in ("sh", "bash", "python3", "python", "flatpak", "gtk-launch", "kitty"): return False
    for p in Path("/proc").iterdir():
        if not p.name.isdigit(): continue
        try:
            if p.stat().st_uid == me and want in [os.path.basename(x) for x in (p / "cmdline").read_text(errors="replace").split("\0")[:2]]: return True
        except OSError: pass
    return False


KNOWN = Path(env("XDG_STATE_HOME") or HOME / ".local/state") / "ararya/startup.json"
def mark_known():
    try: KNOWN.parent.mkdir(parents=True, exist_ok=True); KNOWN.write_text(json.dumps(sorted(f.name for f in CONF.glob("*.desktop")))) if CONF.is_dir() or KNOWN.exists() else None
    except OSError: pass
def news():
    """says so when a program put itself on the list since the last login"""
    try: old = json.loads(KNOWN.read_text())
    except (OSError, ValueError): old = None
    fresh = [a["name"] for a in every() if old is not None and a["on"] and a["id"] not in old and (CONF / a["id"]).exists()]; mark_known()
    if fresh:
        try: subprocess.Popen(["notify-send", "-a", "Ararya Shell", "New at login: " + ", ".join(fresh)[:120], "It put itself on the list. You can turn it off in Settings, Startup apps"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except OSError: pass


def start():
    here = Path(env("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"); mark = here / f"ararya-startup-{env('HYPRLAND_INSTANCE_SIGNATURE') or '0'}"
    try: os.close(os.open(mark, os.O_CREAT | os.O_EXCL, 0o600))
    except FileExistsError: return {"started": [], "again": True}
    news()
    if managed(): return {"started": []}
    out = []
    for a in every():
        if not a["on"] or a["missing"]: continue
        e = {"Exec": a["exec"]}
        if running(e): continue
        try: subprocess.Popen(["setsid", "-f", *split(a["exec"])], cwd=HOME, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); out.append(a["name"])
        except (OSError, ValueError): pass
    return {"started": out}


def main(a):
    what = a[0] if a else "list"
    if what == "run": return start()
    if what in ("on", "off", "remove") and len(a) > 1:
        if "/" in a[1]: return {"error": "No such app"}
        f = CONF / a[1]; base = next((d / a[1] for d in WIDE if (d / a[1]).exists()), None)
        if what == "remove":
            if f.exists() and not base: f.unlink()
        elif f.exists() or base:
            if what == "on": write(f if f.exists() and read(f).get("Exec") else base or f, f, Hidden=None, OnlyShowIn=None, NotShowIn=None, **{"X-GNOME-Autostart-enabled": "true"})
            elif f.exists(): write(f, f, Hidden="true")
            else: write(base, f, Hidden="true")
    elif what == "add" and len(a) > 1:
        src = next((p for d in APPS if d.is_dir() for p in [d / a[1], *d.rglob(a[1])] if p.is_file()), None) if "/" not in a[1] else None
        if not src: return {"error": "That app is not in the menu"}
        write(src, CONF / a[1], Hidden=None, NoDisplay=None, OnlyShowIn=None, NotShowIn=None)
    elif what == "command" and len(a) > 2:
        name, cmd = (re.sub(r"[\x00-\x1f]", " ", x).strip() for x in a[1:3])
        try: ok = bool(shlex.split(cmd))
        except ValueError: ok = False
        if not ok or not name: return {"error": "That command is not complete"}
        slug = "ararya-" + (re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-") or "command"); f = CONF / f"{slug}.desktop"; n = 2
        while f.exists(): f = CONF / f"{slug}-{n}.desktop"; n += 1
        quoted = '"' + re.sub(r'(["`$\\])', r"\\\1", cmd).replace("\\", "\\\\").replace("%", "%%") + '"' if re.search(r"[|&;<>$`*?~]", cmd) else cmd.replace("%", "%%")
        write(["[Desktop Entry]", "Type=Application", f"Name={name}", f"Exec={'sh -c ' if quoted[0] == chr(34) else ''}{quoted}", "Icon=utilities-terminal"], f)
    elif what != "list": return {"error": __doc__}
    if what in ("on", "off", "remove", "add", "command") and KNOWN.exists(): mark_known()
    return {"list": every(), "managed": managed()}


if __name__ == "__main__": print(json.dumps(main(sys.argv[1:])))
