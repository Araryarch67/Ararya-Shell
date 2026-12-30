#!/usr/bin/env python3
"""Updates for this computer from Arch, the AUR, Flatpak, GitHub (apps by Ararya), programs you build from Git, and firmware; and Arch news since the last update.
  updates.py                          looks everywhere at once (JSON). Changes nothing but what Git knows of a source
  updates.py install WHAT...          in a terminal, or a job of job.py: arch, aur, flatpak, own, firmware, git, git:NAME
  updates.py repair unlock|keys       after another program left pacman locked; or when signatures are not known
  updates.py sources                  the programs from Git (JSON)
  updates.py add ADDRESS|FOLDER [NAME]     one more. An address is fetched to ~/.local/src
  updates.py build NAME [COMMAND]     how it is built and installed. It runs when you update it, never before
  updates.py forget NAME              off the list. Its folder and the program stay"""
import calendar, contextlib, email.utils, html, json, os, re, shutil, subprocess, sys, threading, time, urllib.parse, urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path

HOME = Path.home()
BOOK = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config") / "ararya/sources.json"
SRC = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share").parent / "src"
AUR = os.environ.get("ARARYA_AUR", "https://aur.archlinux.org/rpc/v5/info")
# in your own folder: /tmp is open to everybody, and is memory
os.environ.setdefault("CHECKUPDATES_DB", str(Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache") / "ararya-shell/checkup-db"))
ARCH = Path("/var/lib/pacman/local").is_dir()      # the AUR and the news of Arch are of no use elsewhere
JOB = "ARARYA_JOB" in os.environ         # in Ararya Updates, not in a terminal
class Stop(Exception): pass


def run(*cmd, t=120, **k):
    try: return subprocess.run([str(c) for c in cmd], capture_output=True, text=True, errors="replace", timeout=t, stdin=subprocess.DEVNULL, env=dict(os.environ, LC_ALL="C", NO_COLOR="1", GIT_TERMINAL_PROMPT="0"), **k)
    except (OSError, subprocess.TimeoutExpired): return None
def helper(): return next((h for h in ("yay", "paru") if shutil.which(h)), "")
out = {"error": "", "updates": [], "news": [], "download": 0, "restart": not any(Path(d, os.uname().release).is_dir() for d in ("/usr/lib/modules", "/lib/modules", "/run/booted-system/kernel-modules/lib/modules")), "last": 0, "version": "0.0.0", "releases": [], "shellError": "", "checked": int(time.time()),
       "trouble": {}, "helper": helper(), "flatpak": bool(shutil.which("flatpak")), "firmware": bool(shutil.which("fwupdmgr")), "sources": [], "free": 0, "waiting": [], "old": []}
def item(of, name, old, new, size=0, **k): return {"from": of, "name": name, "old": old, "new": new, "size": size, "repo": "", "id": name, "note": ""} | k


# ---- where they come from. Each returns its updates
def arch():
    with contextlib.suppress(OSError): Path(os.environ["CHECKUPDATES_DB"]).parent.mkdir(parents=True, exist_ok=True)
    r = run("checkupdates", "--nocolor")
    if r is None: out["error"] = "The package pacman-contrib is missing"; return []
    if r.returncode not in (0, 2): out["error"] = "Could not reach the package servers"; return []
    l = [item("arch", m[1], m[2], m[3]) for m in (re.match(r"(\S+) (\S+) -> (\S+)", x) for x in r.stdout.splitlines()) if m]
    db = os.environ["CHECKUPDATES_DB"]
    s = run("pacman", "-Sup", "--dbpath", db, "--print-format", "%n %s %r") if l else None
    more = {f[0]: (int(f[1]), f[2]) for f in (x.split() for x in (s.stdout if s else "").splitlines()) if len(f) == 3 and f[1].isdigit()}
    for u in l: u["size"], u["repo"] = more.get(u["name"], (0, ""))
    name = ""
    about = {}
    for x in (run("pacman", "-Qi", "--", *(u["name"] for u in l)).stdout if l else "").splitlines():
        m = re.match(r"(Name|Description)\s*: (.*)", x)
        if m and m[1] == "Name": name = m[2]
        elif m: about[name] = m[2][:160]
    for u in l: u["what"] = about.get(u["name"], "")
    out["download"] = sum(v[0] for v in more.values()); return l
def left():
    """Room on the disk, and settings that came with an update while yours were kept"""
    out["free"] = shutil.disk_usage("/").free
    r = run("find", "/etc", "-name", "*.pacnew", "-type", "f", t=15); out["waiting"] = sorted((r.stdout if r else "").splitlines()); return []
def aur():
    if not ARCH: return []
    q = run("pacman", "-Qm"); mine = dict(x.split()[:2] for x in (q.stdout if q else "").splitlines() if len(x.split()) >= 2)
    if not mine: return []
    if h := helper():          # it also knows whether a -git package has new commits
        r = run(h, "-Qua", "--devel", "--color", "never")
        if r is None or r.returncode and re.search(r"(?i)error|could not|failed|timeout", r.stderr): raise Stop("The AUR did not answer")
        l = [re.match(r"(?:aur/|devel/)?(\S+) (\S+) -> (\S+)(.*)", x.strip()) for x in r.stdout.splitlines()]
        return [item("aur", m[1], m[2], "new commits" if m[3] == "latest-commit" else m[3], repo="aur") for m in l if m and "ignored" not in m[4]]
    names = sorted(mine); got = []
    for i in range(0, len(names), 100):
        with urllib.request.urlopen(urllib.request.Request(AUR + "?" + urllib.parse.urlencode([("arg[]", n) for n in names[i:i + 100]]), headers={"User-Agent": "Ararya-Shell"}), timeout=20) as f: got += json.loads(f.read(5_000_000))["results"]
    return [item("aur", p["Name"], mine[p["Name"]], p["Version"], repo="aur") for p in got if p["Name"] in mine and (v := run("vercmp", p["Version"], mine[p["Name"]])) and v.stdout.strip() == "1"]
def weigh(s):
    m = re.match(r"([\d.,]+)\s*([kMG]?)", s.replace("\xa0", " ")); return int(float(m[1].replace(",", ".")) * {"": 1, "k": 1e3, "M": 1e6, "G": 1e9}[m[2]]) if m else 0
def flatpak():
    if not out["flatpak"]: return []
    have = run("flatpak", "list", "--columns=application,version"); r = run("flatpak", "remote-ls", "--updates", "--columns=name,application,version,download-size")
    if r is None or r.returncode: raise Stop("Flatpak could not look for updates")
    now = dict((x.split("\t") + [""])[:2] for x in (have.stdout if have else "").splitlines() if x); l, seen = [], set()
    for x in r.stdout.splitlines():
        f = (x.split("\t") + ["", "", ""])[:4]
        if f[1] and f[1] not in seen: seen.add(f[1]); l.append(item("flatpak", f[0] or f[1], now.get(f[1], ""), f[2] if f[2] and f[2] != now.get(f[1]) else "new build", weigh(f[3]), id=f[1]))
    return l
STORE = Path(__file__).resolve().parent / "store.py"
def own():
    """Apps that Ararya Store took from GitHub"""
    r = run(sys.executable, "-I", STORE, "fresh", t=60)
    try: d = json.loads(r.stdout)
    except (AttributeError, ValueError): raise Stop("Ararya Store could not look for updates")
    if d.get("trouble"): out["trouble"]["own"] = d["trouble"]
    out["old"] = d.get("old", [])      # updated, but still open as it was
    return [item("own", a["name"], a["old"], a["new"], a["size"], id=a["id"]) for a in d.get("apps", [])]
def firmware():
    if not out["firmware"]: return []
    r = run("fwupdmgr", "get-updates", "--json", "--no-unreported-check", t=60)
    try: d = json.loads(r.stdout) if r else {}
    except ValueError: return []
    return [item("firmware", x.get("Name", "Device"), x.get("Version", ""), x["Releases"][0].get("Version", ""), x["Releases"][0].get("Size", 0), note="Restarts the computer") for x in d.get("Devices", []) if x.get("Releases")]


# ---- programs from Git
def book():
    try: d = json.loads(BOOK.read_text())
    except FileNotFoundError: return {}
    except ValueError: raise Stop(f"{BOOK} is damaged. Repair it or move it away")
    return d if isinstance(d, dict) else {}
def keep(d):
    BOOK.parent.mkdir(parents=True, exist_ok=True); t = BOOK.with_suffix(".new"); t.write_text(json.dumps(d, indent=1) + "\n"); t.replace(BOOK)
def git(p, *a, t=60):
    r = run("git", "-c", "core.hooksPath=/dev/null", "-c", "protocol.ext.allow=never", "-C", p, *a, t=t); return (r.returncode, r.stdout.strip(), r.stderr.strip()) if r else (1, "", "no answer")
def guess(p):
    """How such a project is usually built. Only a proposal, to be read first."""
    p = Path(p); has = lambda n: (p / n).is_file()
    return "makepkg -si" if has("PKGBUILD") else "cargo install --path . --locked" if has("Cargo.toml") and has("Cargo.lock") else "cargo install --path ." if has("Cargo.toml") else "go install ./..." if has("go.mod") \
        else "meson setup build --reconfigure --prefix=$HOME/.local && meson install -C build" if has("meson.build") else "cmake -B build -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=$HOME/.local && cmake --build build -j$(nproc) && cmake --install build" if has("CMakeLists.txt") \
        else "pipx install --force ." if has("pyproject.toml") or has("setup.py") else "make && make install PREFIX=$HOME/.local" if has("Makefile") or has("makefile") else "./install.sh" if has("install.sh") else ""
def source(n, s, fetch=True):
    p = Path(s["dir"]); d = {"name": n, "dir": str(p), "short": str(p).replace(str(HOME), "~", 1), "build": s.get("build", ""), "guess": guess(p), "built": s.get("built", ""), "behind": 0, "now": "", "error": "", "web": "", "log": []}
    if not (p / ".git").exists(): return d | {"error": "Its folder is gone"}
    d["now"] = git(p, "log", "-1", "--format=%h, %cr")[1]; d["web"] = re.sub(r"\.git$", "", re.sub(r"^(?:ssh://)?git@([^:/]+)[:/]", r"https://\1/", git(p, "remote", "get-url", "origin")[1])); d["web"] = d["web"] if d["web"].startswith("https://") else ""
    if git(p, "rev-parse", "--abbrev-ref", "@{u}")[0]: return d | {"error": "It follows no branch on a server"}
    if fetch and git(p, "fetch", "--quiet")[0]: d["error"] = "Its server did not answer"
    d["behind"] = int(git(p, "rev-list", "--count", "HEAD..@{u}")[1] or 0); d["log"] = git(p, "log", "--format=%s", "-n", "12", "HEAD..@{u}")[1].splitlines(); d["old"], d["new"] = (git(p, "rev-parse", "--short", x)[1] for x in ("HEAD", "@{u}"))
    d["waits"] = d["behind"] > 0 or bool(d["build"]) and d["built"] != git(p, "rev-parse", "HEAD")[1]       # pulled, but not built yet
    return d
def sources(fetch=True):
    b = book(); got = {}
    l = [threading.Thread(target=lambda n=n, s=s: got.update({n: source(n, s, fetch)})) for n, s in b.items()]
    for t in l: t.start()
    for t in l: t.join()
    return [got[n] for n in sorted(got)]
def gits():
    out["sources"] = l = sources()
    return [item("git", s["name"], s["old"], s["new"] if s["behind"] else "not built yet", note=f"{s['behind']} new " + ("commit" if s["behind"] == 1 else "commits") + (": " + s["log"][0] if s["log"] else "") if s["behind"] else "") for s in l if s.get("waits")]
RUNS = re.compile(r"core\.(sshcommand|fsmonitor|askpass|gitproxy|hookspath|pager|editor)|credential\..*helper|remote\..*\.(uploadpack|receivepack|proxy|vcs)|include.*\.path|url\..*|filter\..*\.(clean|smudge|process)|diff\..*\.(command|textconv)", re.I)
def add(at, name=""):
    b = book(); away = re.fullmatch(r"(https://|ssh://|git@[\w.-]+:)[^\s]+", at); p = Path(at).expanduser()
    name = re.sub(r"[^\w.+-]+", "-", name or re.sub(r"\.git$", "", at.rstrip("/")).split("/")[-1].split(":")[-1]).strip("-.")
    if not name: raise Stop("Give it a name")
    if name in b: raise Stop("There is already a source with that name")
    if away:
        p = SRC / name
        if p.exists(): raise Stop(f"{p} exists already")
        SRC.mkdir(parents=True, exist_ok=True); r = run("git", "-c", "core.hooksPath=/dev/null", "-c", "protocol.ext.allow=never", "clone", "--quiet", "--", at, p, t=1200)
        if r is None or r.returncode: raise Stop("It could not be fetched: " + ((r.stderr if r else "").strip().splitlines() or ["no answer"])[-1][:200])
    elif not (p / ".git").exists(): raise Stop("That is not a Git address, and not a folder with a Git project")
    else:          # Git runs what the settings inside a folder say, already when it only looks for news
        odd = [k for k in git(p, "config", "--local", "--name-only", "--list")[1].splitlines() if RUNS.fullmatch(k) and not k.startswith("filter.lfs.")]
        if odd: raise Stop(f"The settings in this folder make Git run programs ({odd[0]}). Take that out of .git/config first, if you trust it")
    b[name] = {"dir": str(p.resolve()), "build": "", "built": ""}; keep(b); return {"done": True, "name": name, "guess": guess(p)}
def change(name, **k):
    b = book()
    if name not in b: raise Stop("There is no source with that name")
    if k: b[name] |= k
    else: del b[name]
    keep(b)


# ---- news, and the shell itself
def news():
    if not ARCH: return []
    try:
        for l in Path("/var/log/pacman.log").read_text(errors="replace").splitlines():
            if "starting full system upgrade" in l: when = l[1:].split("]")[0]
        out["last"] = int(time.mktime(time.strptime(when[:19], "%Y-%m-%dT%H:%M:%S")))
    except (OSError, NameError, ValueError): pass
    try:
        with urllib.request.urlopen(os.environ.get("ARARYA_NEWS", "https://archlinux.org/feeds/news/"), timeout=15) as f: feed = ET.fromstring(f.read(2_000_000))
        for i in list(feed.iter("item"))[:5]:
            at = int(email.utils.parsedate_to_datetime(i.findtext("pubDate")).timestamp())
            words = re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]+>", " ", i.findtext("description") or ""))).strip()
            out["news"].append({"title": i.findtext("title"), "link": i.findtext("link") if (i.findtext("link") or "").startswith("https://") else "https://archlinux.org/news/", "time": at, "text": re.sub(r" ([.,;:)])", r"\1", words)[:600], "fresh": at > out["last"]})
    except (OSError, ET.ParseError, TypeError, ValueError): pass
    return []
def itself():
    number = lambda v: tuple(int(x) for x in v.split("."))
    try: out["version"] = (Path(__file__).parent.parent / "VERSION").read_text().strip()
    except OSError: pass
    try:
        ask = urllib.request.Request(os.environ.get("ARARYA_RELEASES", "https://api.github.com/repos/Araryarch67/Ararya-Shell/releases?per_page=10"), headers={"User-Agent": "Ararya-Shell", "Accept": "application/vnd.github+json"})
        with urllib.request.urlopen(ask, timeout=15) as f: found = json.loads(f.read(2_000_000))
        for r in found:
            v = str(r.get("tag_name", "")).removeprefix("v")
            if r.get("draft") or r.get("prerelease") or not re.fullmatch(r"\d+\.\d+\.\d+", v): continue
            out["releases"].append({"version": v, "time": calendar.timegm(time.strptime(r["published_at"], "%Y-%m-%dT%H:%M:%SZ")), "notes": (r.get("body") or "").replace("\r", "").strip()[:4000]})
        out["releases"].sort(key=lambda r: number(r["version"]), reverse=True)
    except (OSError, ValueError, TypeError, AttributeError, KeyError): out["shellError"] = "Could not ask GitHub for new versions"
    return []
def look():
    got = {}
    def one(f):
        try: got[f.__name__] = f()
        except Stop as e: out["trouble"][f.__name__] = str(e)
        except Exception as e: out["trouble"][f.__name__] = "Could not look: " + str(e)[:120]
    l = [threading.Thread(target=one, args=(f,)) for f in (arch, aur, flatpak, own, gits, firmware, news, itself, left)]
    for t in l: t.start()
    for t in l: t.join()
    for f in (arch, aur, flatpak, own, gits, firmware): out["updates"] += got.get(f.__name__) or []
    out["download"] += sum(u["size"] for u in out["updates"] if u["from"] in ("flatpak", "own", "firmware")); return out


# ---- in a terminal
def step(words, cmd, cwd=None):
    print(f"\n\033[1;36m::\033[0m \033[1m{words}\033[0m", flush=True)
    return subprocess.run(cmd, cwd=cwd).returncode == 0
def make(name):
    s = book().get(name)
    if not s: raise Stop("There is no source with that name")
    if not s.get("build"): print(f"   {name} has no build command yet. Write one in Ararya Updates, Sources."); return False
    p = s["dir"]
    if git(p, "status", "--porcelain", "--untracked-files=no")[1]: print(f"   You changed files in {p}, so it is left alone."); return False
    if not step(f"{name}: getting the new code", ["git", "-c", "core.hooksPath=/dev/null", "-C", p, "pull", "--ff-only"]): return False
    if Path(p, ".gitmodules").is_file() and not step(f"{name}: the parts it borrows", ["git", "-C", p, "submodule", "update", "--init", "--recursive"]): return False
    if not step(f"{name}: {s['build']}", ["bash", "-c", s["build"]], p): return False
    change(name, built=git(p, "rev-parse", "HEAD")[1]); return True
def repair(what):
    if what == "unlock":
        r = run("pgrep", "-lx", "pacman|makepkg|yay|paru|packagekitd|pamac-daemon|pamac")
        if r and r.stdout.strip(): raise Stop("It is still in use: " + ", ".join(sorted({x.split()[-1] for x in r.stdout.splitlines()})) + ". Wait until that is done")
        return step("Taking away the old lock", ["sudo", "rm", "-f", "--", "/var/lib/pacman/db.lck"])
    if what == "keys": return step("The newest keys", ["sudo", "pacman", "-Sy", "--needed", "archlinux-keyring"]) and step("Everything else", ["sudo", "pacman", "-Su"])
    raise Stop("There is: unlock, keys")
def install(what):
    bad = []
    for w in what:
        if w == "arch": good = step("Packages from Arch", ["sudo", "pacman", "-Syu"])
        elif w == "aur":
            if "arch" in bad: print("\n   The AUR is skipped: its packages are built against the newest ones from Arch."); good = False
            elif not helper(): print("\n   Packages from the AUR need yay or paru."); good = False
            else: good = step("Packages from the AUR", [helper(), "-Sua", "--devel", *(["--answerclean", "None", "--answerdiff", "All"] if JOB and helper() == "yay" else [])])
        elif w == "flatpak": good = step("Apps from Flatpak", ["flatpak", "update", *(["-y"] if JOB else [])])
        elif w == "own": good = all([step(u["name"], [sys.executable, "-I", str(STORE), "get", "own", u["id"]]) for u in own()]) and "own" not in out["trouble"]
        elif w == "firmware": good = step("Firmware", ["fwupdmgr", "update"])
        elif w == "git": good = all([make(s["name"]) for s in sources() if s.get("waits") and s["build"]])
        elif w.startswith("git:"): good = make(w[4:])
        else: raise Stop("There is: arch, aur, flatpak, own, firmware, git, git:NAME")
        if not good: bad.append(w)
    print("\n" + ("Did not finish: " + ", ".join(bad) + ". Read the lines above." if bad else "Everything is installed" if JOB else "Done. You can close this window.")); return not bad


def main():
    w, *a = sys.argv[1:] or [""]
    if w == "": print(json.dumps(look()))
    elif w == "install" and a:
        good = False
        try: good = install(a)
        except KeyboardInterrupt: print("\nStopped.")
        if JOB: return not good
        run("qs", "ipc", "call", "updates", "again", t=5)
        if sys.stdin.isatty():
            try: input()
            except (EOFError, KeyboardInterrupt): pass
        return not good
    elif w == "repair" and a:
        good = repair(a[0]); print("Repaired. You can try again" if good else "That did not work"); return not good
    elif w == "sources": print(json.dumps(sources("fetch" in a)))
    elif w == "add" and a: print(json.dumps(add(*a[:2])))
    elif w == "build" and a: change(a[0], build=" ".join(a[1:]).strip()); print(json.dumps({"done": True}))
    elif w == "forget" and a: change(a[0]); print(json.dumps({"done": True}))
    else: sys.exit(__doc__)
if __name__ == "__main__":
    try: sys.exit(main())
    except Stop as e: print(json.dumps({"error": str(e)}) if not sys.stdout.isatty() else str(e)); sys.exit(1)
