#!/usr/bin/env python3
"""Lock screen themes from qylock by Darkkal44 (GPL-3.0, github.com/Darkkal44/qylock).
  qylock.py list          every theme, with its size, preview and state (JSON)
  qylock.py use NAME      download a theme if needed and lock with it; "" for the built-in look
  qylock.py login NAME    copy a downloaded theme to SDDM; run as root through pkexec
  qylock.py remove NAME   delete a downloaded theme
Files come from one fixed commit and are checked against the hashes GitHub lists for it."""
import hashlib, json, os, pwd, re, shutil, subprocess, sys, urllib.parse, urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

COMMIT = "4bf1400a0383695fb6d3e12b28c35f996a3db9a4"
REPO = "Darkkal44/qylock"
NAME = re.compile(r"[A-Za-z0-9_-]+(/[A-Za-z0-9_-]+)?")


def home():
    # under pkexec, the files are those of the user who asked
    return Path(pwd.getpwuid(int(os.environ["PKEXEC_UID"])).pw_dir) if "PKEXEC_UID" in os.environ else Path.home()


ROOT = (home() / ".local/share" if "PKEXEC_UID" in os.environ else Path(os.environ.get("XDG_DATA_HOME") or home() / ".local/share")) / "ararya/qylock"
CHOICE = Path(os.environ.get("XDG_CONFIG_HOME") or home() / ".config") / "ararya-lock/theme"


def fetch(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "ararya-shell"}), timeout=60) as r: return r.read()


def tree():
    cache = ROOT / f"tree-{COMMIT[:10]}.json"
    if not cache.exists():
        data = json.loads(fetch(f"https://api.github.com/repos/{REPO}/git/trees/{COMMIT}?recursive=1"))
        files = {x["path"]: [x["sha"], x["size"]] for x in data["tree"] if x["type"] == "blob" and x["mode"] != "120000"}
        cache.parent.mkdir(parents=True, exist_ok=True)
        cache.write_text(json.dumps(files))
    return json.loads(cache.read_text())


def get(path, sha):
    out = ROOT / path
    if ".." in Path(path).parts or not out.resolve().is_relative_to(ROOT.resolve()): raise ValueError(path)
    if out.exists(): return out
    data = fetch(f"https://raw.githubusercontent.com/{REPO}/{COMMIT}/{urllib.parse.quote(path)}")
    if hashlib.sha1(b"blob %d\0" % len(data) + data).hexdigest() != sha: raise ValueError(f"{path} does not match its hash")
    out.parent.mkdir(parents=True, exist_ok=True)
    tmp = out.with_name(out.name + ".part")
    tmp.write_bytes(data)
    tmp.replace(out)
    return out


def themes(files):
    return sorted((p[len("themes/"):-len("/Main.qml")] for p in files if p.startswith("themes/") and p.endswith("/Main.qml") and NAME.fullmatch(p[len("themes/"):-len("/Main.qml")])), key=str.lower)


def listing():
    files = tree()
    now = CHOICE.read_text().strip() if CHOICE.exists() else ""
    names = themes(files)
    with ThreadPoolExecutor(8) as pool:
        def picture(n):
            for p in (f"themes/{n}/preview.jpg", f"themes/{n}/preview.png"):
                if p in files:
                    try: return str(get(p, files[p][0]))
                    except OSError: return ""
            return ""
        pictures = list(pool.map(picture, names))
    try: login = re.search(r"^Current=(.*)$", Path("/etc/sddm.conf.d/theme.conf").read_text(), re.M)[1]
    except (OSError, TypeError): login = ""
    print(json.dumps({"now": now, "login": login, "themes": [{"id": n, "name": n.split("/")[-1].replace("_", " ").replace("-", " ").title(), "preview": p,
        "size": sum(s for f, (_, s) in files.items() if f.startswith(f"themes/{n}/")), "have": (ROOT / "themes" / n / "Main.qml").exists()} for n, p in zip(names, pictures)]}))


def use(name):
    if name:
        files = tree()
        if name not in themes(files): sys.exit(f"No theme called {name}")
        want = [(p, h) for p, (h, _) in files.items() if p.startswith((f"themes/{name}/", "quickshell-lockscreen/imports/"))]
        # Main.qml last, so a theme that is only half there never counts as downloaded
        last = f"themes/{name}/Main.qml"
        with ThreadPoolExecutor(6) as pool: list(pool.map(lambda x: get(*x), [w for w in want if w[0] != last]))
        get(last, files[last][0])
    CHOICE.parent.mkdir(parents=True, exist_ok=True)
    CHOICE.write_text(name + "\n")


def login(name):
    source = ROOT / "themes" / name
    if os.geteuid() != 0 or not NAME.fullmatch(name) or not (source / "Main.qml").is_file(): sys.exit("Cannot install this theme")
    target = Path("/usr/share/sddm/themes") / name.split("/")[-1]
    new = target.with_name(target.name + ".new")
    shutil.rmtree(new, ignore_errors=True)
    # links are left out: this runs as root on files the user can change
    shutil.copytree(source, new, ignore=lambda d, names: [n for n in names if (Path(d) / n).is_symlink()], copy_function=shutil.copyfile)
    for p in [new, *new.rglob("*")]: p.chmod(0o755 if p.is_dir() else 0o644)
    if target.exists(): shutil.rmtree(target)
    new.rename(target)
    conf = Path("/etc/sddm.conf.d/theme.conf")
    conf.parent.mkdir(exist_ok=True)
    conf.write_text(f"[Theme]\nCurrent={target.name}\n")


def remove(name):
    if not NAME.fullmatch(name): sys.exit("No such theme")
    if CHOICE.exists() and CHOICE.read_text().strip() == name: CHOICE.write_text("\n")
    keep = [p for p in (ROOT / "themes" / name).rglob("*") if p.is_file() and not p.name.startswith("preview.")]
    for p in keep: p.unlink()


try:
    if sys.argv[1:] == ["list"]: listing()
    elif len(sys.argv) == 3 and sys.argv[1] in ("use", "login", "remove"): {"use": use, "login": login, "remove": remove}[sys.argv[1]](sys.argv[2])
    else: sys.exit(__doc__)
except (OSError, ValueError) as e: sys.exit(f"{type(e).__name__}: {e}")
