#!/usr/bin/env python3
"""Backups of the home folder to another disk, encrypted, through restic (JSON).
  backup.py state                  disks, and the backups on the chosen one
  backup.py setup UUID             password on standard input; opens backups that are there already
  backup.py run                    prints progress, then the result
  backup.py files ID FOLDER        what a backup holds
  backup.py restore ID PATH        puts a copy in ~/Restored, never over your files
  backup.py find ID WORDS          files with that name, anywhere in a backup
  backup.py check                  reads a part of the backups again and says whether they are whole
  backup.py key                    the password this computer keeps, to write it down
  backup.py skip PATH on|off       leaves a folder out from the next backup on
  backup.py eject                  lets go of the disk, so it can be pulled out
  backup.py mount UUID | leave     leave: forget the disk here; the backups on it stay
"""
import json, os, re, subprocess, sys, tempfile, time
from pathlib import Path

HOME = Path.home()
CONF = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config") / "ararya"
FILE, KEY = CONF / "backup.json", CONF / "backup.key"
NAME = "Ararya Backup"
sys.dont_write_bytecode = True


def out(**d): print(json.dumps(d), flush=True)
def load():
    try: d = json.loads(FILE.read_text()); return d if isinstance(d, dict) else {}
    except (OSError, ValueError): return {}
def skips(): return [p for p in load().get("skip") or [] if isinstance(p, str) and p.startswith(str(HOME) + "/")]
def write(p, text):
    CONF.mkdir(parents=True, exist_ok=True)
    new = p.with_name(p.name + ".new")
    with open(os.open(new, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as f: f.write(text)
    new.replace(p)
def store(**d): write(FILE, json.dumps(load() | d))


def disks():
    """Partitions with a file system on any disk that does not hold the home folder."""
    tree = json.loads(subprocess.run(["lsblk", "-J", "-b", "-o", "PATH,TYPE,UUID,LABEL,SIZE,FSTYPE,MOUNTPOINTS,FSAVAIL,TRAN,RM,HOTPLUG,MODEL"], capture_output=True, text=True).stdout or '{"blockdevices":[]}')["blockdevices"]
    mine = re.sub(r"\[.*\]$", "", subprocess.run(["findmnt", "-n", "-o", "SOURCE", "-T", str(HOME)], capture_output=True, text=True).stdout.strip())
    found = []
    def under(n): return [n] + [x for k in n.get("children", []) for x in under(k)]
    for d in tree:
        all_ = under(d)
        if d["type"] in ("rom", "loop") or (d["path"] or "").startswith("/dev/zram") or any(n["path"] == mine for n in all_): continue
        away = bool(d["rm"] or d["hotplug"] or d["tran"] == "usb")
        for n in all_:
            if not n["uuid"] or n["fstype"] in (None, "swap", "crypto_LUKS", "LVM2_member", "linux_raid_member") or n["fstype"] == "vfat" and n["size"] < 2e9: continue
            at = next((m for m in n["mountpoints"] or [] if m and m.startswith("/")), "")
            found.append({"uuid": n["uuid"], "path": n["path"], "name": n["label"] or (d["model"] or "").strip() or n["path"], "size": n["size"], "free": n["fsavail"] or 0, "at": at, "away": away,
                          "used": bool(at) and (Path(at) / NAME / "config").is_file()})
    return found


def chosen(uuid=None):
    uuid = uuid or load().get("uuid")
    return next((d for d in disks() if d["uuid"] == uuid), None) if uuid else None


def restic(repo, *a, key=KEY, **k):
    env = {x: v for x, v in os.environ.items() if not x.startswith("RESTIC_")}
    return ["nice", "-n", "15", "ionice", "-c", "3", "restic", "-r", str(repo), "--password-file", str(key), *a], {"env": env, "text": True, **k}
def call(repo, *a, **k):
    cmd, opt = restic(repo, *a, **k)
    return subprocess.run(cmd, capture_output=True, **opt)
def why(p):
    if p.returncode == 12 or "wrong password" in p.stderr: return "That password does not open these backups"
    if p.returncode == 11: return "Another program is using these backups"
    if "no space left" in p.stderr.lower(): return "The disk is full"
    last = [l for l in p.stderr.splitlines() if l.strip()]
    try: return json.loads(last[-1]).get("message", "")[:200]
    except (IndexError, ValueError, AttributeError): return (last[-1] if last else "restic stopped")[:200]


def state():
    c, all_ = load(), disks()
    d = next((d for d in all_ if d["uuid"] == c.get("uuid")), None)
    have = any((Path(p) / "restic").exists() for p in os.environ.get("PATH", "").split(":"))
    s = {"restic": have, "set": bool(c) and KEY.exists(), "disks": all_, "disk": d, "name": c.get("name", ""), "skip": skips(), "checked": c.get("checked", 0), "last": c.get("last", 0), "size": c.get("size", 0), "items": [], "error": c.get("error", "")}
    if s["set"] and d and d["at"] and have:
        if not d["used"]: s["error"] = "The backups are gone from this disk"
        else:
            p = call(Path(d["at"]) / NAME, "snapshots", "--json", "--no-lock")
            if p.returncode: s["error"] = why(p)
            else: s["items"] = [{"id": i["short_id"], "time": i["time"], "host": i["hostname"], "home": i["paths"][0], "size": (i.get("summary") or {}).get("total_bytes_processed", 0), "added": (i.get("summary") or {}).get("data_added_packed", 0)} for i in reversed(json.loads(p.stdout) or [])]
    out(**s)


def setup(uuid):
    word = sys.stdin.readline().rstrip("\n")
    d = chosen(uuid)
    if not d or not d["at"]: return out(error="That disk is not connected")
    if len(word) < 8: return out(error="Use at least 8 characters")
    if not os.access(d["at"], os.W_OK): return out(error="You can not write on this disk")
    new = KEY.with_name("backup.key.try"); write(new, word)
    try:
        repo = Path(d["at"]) / NAME
        p = call(repo, "cat", "config", key=new) if d["used"] else call(repo, "init", key=new)
        if p.returncode: return out(error=why(p))
        new.replace(KEY)
    finally: new.unlink(missing_ok=True)
    write(FILE, json.dumps({"uuid": d["uuid"], "name": d["name"]}))
    out(done=True, old=d["used"])


def leave_out():
    """Things that can be fetched or made again, plus games and virtual machines."""
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import clean
    paths = [HOME / ".cache", HOME / ".local/share/Trash", HOME / ".local/share/Steam/steamapps/common", HOME / ".local/share/Steam/steamapps/shadercache", Path(os.environ.get("ARARYA_VMS") or HOME / "VMs"), *(HOME / c[0] for c in clean.CACHES), *(p for p, _ in clean.folders()), *skips()]
    return "".join(re.sub(r"([\\*?\[\]])", r"\\\1", str(p)).replace("$", "$$") + "\n" for p in paths if "\n" not in str(p))


def run():
    c, d = load(), chosen()
    if not c or not KEY.exists(): return out(error="Choose a disk first")
    if not d or not d["at"]: return out(error="The backup disk is not connected")
    repo = Path(d["at"]) / NAME
    if not d["used"]: return out(error="The backups are gone from this disk")
    if not os.access(d["at"], os.W_OK): return out(error="The disk can only be read. Unplug it, plug it in again, and repair it in Ararya Disks if that does not help")
    call(repo, "unlock")                               # only locks of programs that no longer run
    with tempfile.NamedTemporaryFile("w", suffix=".skip") as f:
        f.write(leave_out()); f.flush()
        cmd, opt = restic(repo, "backup", "--json", "--one-file-system", "--exclude-caches", "--tag", "ararya", "--exclude-file", f.name, str(HOME))
        with tempfile.TemporaryFile("w+") as err:
            p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=err, **opt)
            done, last = {}, 0
            for l in p.stdout:
                try: m = json.loads(l)
                except ValueError: continue
                if m.get("message_type") == "summary": done = m
                elif m.get("message_type") == "status" and time.monotonic() - last > 0.4: last = time.monotonic(); out(part=m.get("percent_done", 0), files=m.get("files_done", 0))
            p.wait(); err.seek(0); p.stderr = err.read()
    if p.returncode not in (0, 3) or not done:          # 3: some files could not be read
        e = why(p); store(error=e); return out(error=e)
    out(part=1, tidy=True)
    skipped = len({json.loads(l).get("item") for l in p.stderr.splitlines() if l.startswith('{') and '"error"' in l}) if p.returncode == 3 else 0
    t = call(repo, "forget", "--tag", "ararya", "--group-by", "host,paths", "--keep-daily", "7", "--keep-weekly", "5", "--keep-monthly", "12", "--prune")
    note = "" if t.returncode == 0 else "Old backups were not cleared: " + why(t)
    store(last=int(time.time()), size=done.get("total_bytes_processed", 0), error=note)
    out(done=True, added=done.get("data_added_packed", done.get("data_added", 0)), files=done.get("files_new", 0) + done.get("files_changed", 0), skipped=skipped, note=note)


def repo_here():
    d = chosen()
    return Path(d["at"]) / NAME if d and d["at"] and d["used"] and KEY.exists() else None


def files(snap, folder):
    repo = repo_here()
    if not repo or not re.fullmatch(r"[0-9a-f]{8,64}", snap): return out(error="The backup disk is not connected")
    p = call(repo, "ls", "--json", "--no-lock", snap, folder)
    if p.returncode: return out(error=why(p))
    items = []
    for l in p.stdout.splitlines():
        try: m = json.loads(l)
        except ValueError: continue
        if m.get("struct_type", m.get("message_type")) == "node" and str(Path(m["path"]).parent) == folder.rstrip("/"): items.append({"name": m["name"], "path": m["path"], "dir": m["type"] == "dir", "size": m.get("size", 0), "time": m.get("mtime", "")})
    out(items=sorted(items, key=lambda i: (not i["dir"], i["name"].lower())))


def find(snap, words):
    repo = repo_here(); words = " ".join(words.split())
    if not repo or not re.fullmatch(r"[0-9a-f]{8,64}", snap): return out(error="The backup disk is not connected")
    if len(words) < 2: return out(items=[])
    p = call(repo, "find", "--json", "--no-lock", "-i", "-s", snap, "--", "*" + re.sub(r"([\\*?\[\]])", r"\\\1", words) + "*")
    if p.returncode: return out(error=why(p))
    try: got = [m for s in json.loads(p.stdout or "[]") or [] for m in s.get("matches") or []]
    except (ValueError, AttributeError): got = []
    items = [{"name": os.path.basename(m["path"]), "path": m["path"], "dir": m.get("type") == "dir", "size": m.get("size", 0), "time": m.get("mtime", "")} for m in got]
    out(items=sorted(items, key=lambda i: (not i["dir"], i["path"].count("/"), i["name"].lower()))[:300], found=len(items))


def check():
    repo = repo_here()
    if not repo: return out(error="The backup disk is not connected")
    call(repo, "unlock"); p = call(repo, "check", "--read-data-subset=5%")
    if p.returncode: return out(error="Something in these backups is damaged. Start new ones on another disk, and keep this one until then" if p.returncode != 11 else why(p))
    store(checked=int(time.time())); out(done=True)


def skip(path, on):
    p = os.path.normpath(path)
    if not p.startswith(str(HOME) + "/"): return out(error="Choose a folder in your home folder")
    store(skip=[x for x in skips() if x != p] + ([p] if on else [])); out(done=True)


def eject():
    d = chosen()
    if not d or not d["at"]: return out(error="That disk is not connected")
    p = subprocess.run(["udisksctl", "unmount", "-b", d["path"]], capture_output=True, text=True)
    if p.returncode: return out(error="Something still uses this disk. Close its files first" if "busy" in p.stderr.lower() else p.stderr.strip()[:200])
    if d["away"]: subprocess.run(["udisksctl", "power-off", "-b", d["path"]], capture_output=True)
    out(done=True)


def restore(snap, path):
    repo = repo_here()
    if not repo or not re.fullmatch(r"[0-9a-f]{8,64}", snap): return out(error="The backup disk is not connected")
    if not path.startswith("/") or ".." in path.split("/"): return out(error="No such file")
    base = HOME / "Restored" / time.strftime("%Y-%m-%d %H.%M.%S")
    to = next(p for n in range(1, 1000) if not (p := base if n == 1 else base.with_name(f"{base.name} ({n})")).exists()); to.mkdir(parents=True)
    parent, name = os.path.split(path.rstrip("/"))
    p = call(repo, "restore", f"{snap}:{parent or '/'}", "--no-lock", "--include", "/" + re.sub(r"([\\*?\[\]])", r"\\\1", name), "--target", str(to))
    got = to / name
    if p.returncode or not os.path.lexists(got):
        try: to.rmdir()
        except OSError: pass
        return out(error=why(p) if p.returncode else "That file is not in this backup")
    out(done=True, to=str(got))


a = sys.argv[1:]
if a == ["state"]: state()
elif a[:1] == ["setup"] and len(a) == 2: setup(a[1])
elif a == ["run"]: run()
elif a[:1] == ["files"] and len(a) == 3: files(*a[1:])
elif a[:1] == ["restore"] and len(a) == 3: restore(*a[1:])
elif a[:1] == ["find"] and len(a) == 3: find(*a[1:])
elif a == ["check"]: check()
elif a == ["key"]: out(**({"key": KEY.read_text()} if KEY.exists() else {"error": "There is no password here yet"}))
elif a[:1] == ["skip"] and len(a) == 3: skip(a[1], a[2] == "on")
elif a == ["eject"]: eject()
elif a[:1] == ["mount"] and len(a) == 2:
    d = chosen(a[1]); p = subprocess.run(["udisksctl", "mount", "-b", d["path"]], capture_output=True, text=True) if d else None
    out(**({"done": True} if p and p.returncode == 0 else {"error": p.stderr.strip()[:200] if p else "That disk is not connected"}))
elif a == ["leave"]: FILE.unlink(missing_ok=True); KEY.unlink(missing_ok=True); out(done=True)
else: sys.exit(__doc__)
