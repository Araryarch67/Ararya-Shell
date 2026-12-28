#!/usr/bin/env python3
"""Lock screen themes from qylock by Darkkal44 (GPL-3.0, github.com/Darkkal44/qylock).
  qylock.py list          every theme, with its size, preview and state (JSON)
  qylock.py use NAME      download a theme if needed and lock with it; "" for the built-in look
  qylock.py greet NAME    download a theme if needed and use it for the login screen (SDDM); "" for the plain one
  qylock.py first        a theme for a login screen that has none yet
  qylock.py login NAME    the part of greet that needs an administrator (pkexec)
  qylock.py fetch NAME    only download it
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


ROOT = Path(os.environ["ARARYA_QYLOCK"]) if "ARARYA_QYLOCK" in os.environ else (home() / ".local/share" if "PKEXEC_UID" in os.environ else Path(os.environ.get("XDG_DATA_HOME") or home() / ".local/share")) / "ararya/qylock"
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
    print(json.dumps({"now": now, "login": (said() or [(None, "")])[-1][1], "sddm": os.path.basename(os.path.realpath("/etc/systemd/system/display-manager.service")) == "sddm.service", "greeter": shutil.which("sddm-greeter-qt6") or "", "themes": [{"id": n, "name": n.split("/")[-1].replace("_", " ").replace("-", " ").title(), "preview": p,
        "size": sum(s for f, (_, s) in files.items() if f.startswith(f"themes/{n}/")), "have": (ROOT / "themes" / n / "Main.qml").exists()} for n, p in zip(names, pictures)]}))


def use(name):
    if name:
        fetched(name)
    CHOICE.parent.mkdir(parents=True, exist_ok=True)
    CHOICE.write_text(name + "\n")


def fetched(name):
    """downloads a theme that is not there yet"""
    files = tree()
    if name not in themes(files): sys.exit(f"No theme called {name}")
    want = [(p, h) for p, (h, _) in files.items() if p.startswith((f"themes/{name}/", "quickshell-lockscreen/imports/"))]
    # Main.qml last, so a theme that is only half there never counts as downloaded
    last = f"themes/{name}/Main.qml"
    with ThreadPoolExecutor(6) as pool: list(pool.map(lambda x: get(*x), [w for w in want if w[0] != last]))
    get(last, files[last][0])


# ---- the login screen, SDDM
SYS = Path(os.environ.get("ARARYA_SDDM") or "/")
OURS, LOOKS = SYS / "etc/sddm.conf.d/theme.conf", SYS / "usr/share/sddm/themes"
CURRENT = re.compile(r"^([ \t]*Current[ \t]*=)[ \t]*(.*?)[ \t]*$", re.M)


def part(text):
    """where [Theme] begins and ends in a file, or None"""
    m = re.search(r"^[ \t]*\[Theme\][ \t]*$\n?", text, re.M)
    if not m: return None
    end = re.search(r"^[ \t]*\[", text[m.end():], re.M)
    return m.end(), m.end() + end.start() if end else len(text)


def said():
    """the files that name a theme, in the order SDDM reads them: the last one counts"""
    out = []
    for f in [*sorted((SYS / "usr/lib/sddm/sddm.conf.d").glob("*")), *sorted((SYS / "etc/sddm.conf.d").glob("*")), SYS / "etc/sddm.conf"]:
        try: text = f.read_text(errors="replace")
        except OSError: continue
        at = part(text); m = CURRENT.search(text, *at) if at else None
        if m: out.append((f, m[2]))
    return out


def name_it(f, name):
    """changes only the name of the theme and keeps what else is in the file"""
    text = f.read_text(errors="replace") if f.exists() else ""
    if text and not text.endswith("\n"): text += "\n"
    at = part(text)
    if not at: text = (text.rstrip() + "\n\n" if text.strip() else "") + f"[Theme]\nCurrent={name}\n"
    elif CURRENT.search(text, *at): text = text[:at[0]] + CURRENT.sub(lambda m: m[1] + name, text[at[0]:at[1]]) + text[at[1]:]
    else: text = text[:at[0]] + f"Current={name}\n" + text[at[0]:]
    f.parent.mkdir(parents=True, exist_ok=True); new = f.with_name(f".{f.name}.new"); new.write_text(text); new.chmod(0o644); new.replace(f)


LACKS = {"QtMultimedia": ("QtMultimedia", "qt6-multimedia"), "Qt5Compat.GraphicalEffects": ("Qt5Compat/GraphicalEffects", "qt6-5compat"), "QtQuick.VirtualKeyboard": ("QtQuick/VirtualKeyboard", "qt6-virtualkeyboard")}
QML = [d for d in map(Path, ("/usr/lib/qt6/qml", "/usr/lib64/qt6/qml", "/usr/lib/x86_64-linux-gnu/qt6/qml", "/usr/lib/aarch64-linux-gnu/qt6/qml")) if d.is_dir()]
def lacks(name):
    """packages the login screen needs to draw a theme"""
    text = "".join(f.read_text(errors="replace") for f in (ROOT / "themes" / name).rglob("*.qml"))
    return [p for k, (d, p) in LACKS.items() if re.search(rf"^\s*import\s+{re.escape(k)}\b", text, re.M) and QML and not any((q / d).is_dir() for q in QML)]


def greet(name):
    """a theme for the login screen: downloaded as you, put in place with your password"""
    if name:
        fetched(name)
        if miss := lacks(name): sys.exit("This theme needs " + " and ".join(miss) + ". Install it from Ararya Store first")
    how = (os.environ.get("ARARYA_ROOT") or "pkexec").split()
    # pkexec tells who asked, with sudo the home folder would be the one of root
    if how[0] == "sudo": how += ["env", f"ARARYA_QYLOCK={ROOT}"]
    sys.exit(subprocess.run([*how, "python3", "-I", str(Path(__file__).resolve()), "login", name]).returncode)


FIRST = "pixel-dusk-city"      # small, dark, and an arcade could be around the corner
def first(new=False):
    """for a login screen without a choice of yours. What stands in /usr/lib came with the distribution; right after the installation all of it did"""
    if new or not any(name for f, name in said() if SYS / "usr/lib" not in f.parents): greet(FIRST)


def login(name):
    source = ROOT / "themes" / name
    if os.geteuid() != 0 and "ARARYA_SDDM" not in os.environ or name and (not NAME.fullmatch(name) or not (source / "Main.qml").is_file()): sys.exit("Cannot install this theme")
    short = name.split("/")[-1]
    if name:
        target = LOOKS / short
        new = target.with_name(target.name + ".new")
        shutil.rmtree(new, ignore_errors=True)
        # links are left out: this runs as root on files the user can change
        shutil.copytree(source, new, ignore=lambda d, names: [n for n in names if (Path(d) / n).is_symlink()], copy_function=shutil.copyfile)
        (new / ".ararya").write_text("Put here by Ararya Shell\n")
        for p in [new, *new.rglob("*")]: p.chmod(0o755 if p.is_dir() else 0o644)
        if target.exists(): shutil.rmtree(target)
        new.rename(target)
    name_it(OURS, short)
    # another file may have the last word
    for f, now in reversed(said()):
        if f == OURS: break
        if now != short:
            keep = f.with_name(f.name + ".before-ararya") if f.parent == SYS / "etc" else SYS / "etc" / f"{f.name}.before-ararya"
            if not keep.exists(): shutil.copy2(f, keep)
            name_it(f, short)
    # the ones chosen before are of no use any more
    for d in LOOKS.iterdir() if LOOKS.is_dir() else []:
        if d.name != short and not d.is_symlink() and (d / ".ararya").is_file(): shutil.rmtree(d)


def remove(name):
    if not NAME.fullmatch(name): sys.exit("No such theme")
    if CHOICE.exists() and CHOICE.read_text().strip() == name: CHOICE.write_text("\n")
    keep = [p for p in (ROOT / "themes" / name).rglob("*") if p.is_file() and not p.name.startswith("preview.")]
    for p in keep: p.unlink()


try:
    if sys.argv[1:] == ["list"]: listing()
    elif sys.argv[1] == "first" and sys.argv[2:] in ([], ["new"]): first(bool(sys.argv[2:]))
    elif len(sys.argv) == 3 and sys.argv[1] in ("use", "greet", "login", "fetch", "remove"): {"use": use, "greet": greet, "login": login, "fetch": fetched, "remove": remove}[sys.argv[1]](sys.argv[2])
    else: sys.exit(__doc__)
except (OSError, ValueError) as e: sys.exit(f"{type(e).__name__}: {e}")
