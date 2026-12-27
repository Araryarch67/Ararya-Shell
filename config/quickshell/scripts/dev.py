#!/usr/bin/env python3
"""Servers that listen on this computer and recent projects (JSON).
  dev.py [servers]
  dev.py about FOLDER    what would be lost with a project
  dev.py trash FOLDER    moves a project to the Trash. Databases stay"""
import json, os, re, subprocess, sys
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

HOME = Path.home()
KINDS = [("artisan", "Laravel"), ("next.config.*", "Next.js"), ("nuxt.config.*", "Nuxt"), ("svelte.config.*", "Svelte"), ("astro.config.*", "Astro"), ("angular.json", "Angular"), ("vite.config.*", "Vite"),
         ("manage.py", "Django"), ("Cargo.toml", "Rust"), ("go.mod", "Go"), ("composer.json", "PHP"), ("package.json", "Node.js"), ("pyproject.toml", "Python"), ("requirements.txt", "Python"), ("CMakeLists.txt", "C++")]


def root_of(p):
    for q in [p, *p.parents]:
        if q in (HOME, Path("/")): return None
        if (q / ".git").exists() or (q / "package.json").exists(): return q
    return None


def servers():
    out = {}
    for l in subprocess.run(["ss", "-Hltnp"], capture_output=True, text=True).stdout.splitlines():
        f = l.split(None, 5)
        if len(f) < 6: continue                                   # belongs to somebody else
        host, port = f[3].rsplit(":", 1)
        m = re.search(r'\("([^"]*)",pid=(\d+)', f[5])
        if not m: continue
        pid, key = int(m[2]), (int(port), int(m[2]))
        if key in out: out[key]["open"] |= not host.startswith(("127.", "[::1]")); continue
        try: cwd = Path(os.readlink(f"/proc/{pid}/cwd"))
        except OSError: cwd = HOME
        args = Path(f"/proc/{pid}/cmdline").read_bytes().decode(errors="replace").split("\0") if Path(f"/proc/{pid}/cmdline").exists() else []
        at = root_of(cwd) if cwd.is_relative_to(HOME) and not any(p.startswith(".") for p in cwd.relative_to(HOME).parts) else None
        start = Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()[19] if Path(f"/proc/{pid}/stat").exists() else ""
        out[key] = {"port": int(port), "pid": pid, "start": start, "app": m[1], "cmd": " ".join(os.path.basename(a) for a in args[:3] if a)[:80],
                    "project": at.name if at else "", "dir": str(at or ""), "open": not host.startswith(("127.", "[::1]"))}
    return sorted(out.values(), key=lambda s: (not s["project"], s["port"]))


def projects():
    from parts.web import projects as web
    found = []
    def walk(d, deep):
        try: kids = [e for e in os.scandir(d) if e.is_dir(follow_symlinks=False)]
        except OSError: return
        if any(k.name == ".git" for k in kids) or (Path(d) / "package.json").exists(): found.append(Path(d)); return
        if deep:
            for k in kids:
                if not k.name.startswith(".") and k.name not in ("node_modules", "Downloads", "Pictures", "Videos", "Music", "Games", "venv"): walk(k.path, deep - 1)
    walk(HOME, 4)
    out = []
    for p in found:
        when = max((q.stat().st_mtime for q in (p, p / ".git/index", p / ".git/HEAD", p / "src", p / "package.json") if q.exists()), default=0)
        head = (p / ".git/HEAD").read_text().strip() if (p / ".git/HEAD").is_file() else ""
        out.append({"name": p.name, "dir": str(p), "short": "~/" + str(p.parent.relative_to(HOME)) if p.parent != HOME else "~", "time": int(when), "web": web.front(p)[0] is not None,
                    "branch": head.removeprefix("ref: refs/heads/") if head.startswith("ref:") else "", "kind": next((k for g, k in KINDS if any(p.glob(g))), "")})
    return sorted(out, key=lambda p: -p["time"])[:40]


def project(at):
    """Only a real project below your home, never something that holds others."""
    p = Path(at)
    if not p.is_absolute() or p.is_symlink() or not p.is_dir() or p.resolve() != p or HOME not in p.parents or any(x.startswith(".") for x in p.relative_to(HOME).parts): raise ValueError("That is not a project in your home folder")
    if not ((p / ".git").exists() or (p / "package.json").exists() or (p / "composer.json").exists()): raise ValueError("That is not a project")
    return p
def about(p):
    git = lambda *a: subprocess.run(["git", "-c", "core.fsmonitor=false", "-C", str(p), *a], capture_output=True, text=True, errors="replace", stdin=subprocess.DEVNULL).stdout.splitlines()
    size = subprocess.run(["du", "-sb", str(p)], capture_output=True, text=True).stdout.split()
    has = (p / ".git").exists(); trees = [l[9:] for l in git("worktree", "list", "--porcelain") if l.startswith("worktree ")] if has else []
    return {"git": has, "changed": len(git("status", "--porcelain")) if has else 0, "only": int((git("rev-list", "--count", "--branches", "--not", "--remotes") or ["0"])[0]) if has else 0, "stash": len(git("stash", "list")) if has else 0,
            "remote": bool(git("remote")) if has else False, "copies": max(0, len(trees) - 1) if trees and trees[0] == str(p) else 0, "size": int(size[0]) if size else 0,
            "runs": [f"{s['app']} on {s['port']}" for s in servers() if s["dir"] and (Path(s["dir"]) == p or p in Path(s["dir"]).parents)]}
def trash(p):
    from parts.web import config, power, projects as web
    s = next((s for s in web.found(config.load()).values() if s["dir"] and Path(s["dir"]).resolve() == p), None)
    if s: power.onoff(False, s["name"])
    if r := about(p)["runs"]: raise ValueError("Still running in it: " + ", ".join(r) + ". Stop that first, under Open ports")
    if s and not s["linked"]: power.remove(s["name"]); return
    r = subprocess.run(["gio", "trash", str(p)], capture_output=True, text=True)
    if r.returncode: raise ValueError("It could not be moved to the Trash: " + r.stderr.strip()[:200])
    if s: power.remove(s["name"])                # and off the list of sites


if sys.argv[1:2] in (["about"], ["trash"]) and len(sys.argv) == 3:
    try: p = project(sys.argv[2]); print(json.dumps(about(p) if sys.argv[1] == "about" else trash(p) or {"done": True}))
    except Exception as e: print(json.dumps({"error": str(e) or "That did not work"}))
    sys.exit()
print(json.dumps({"servers": servers()} if sys.argv[1:] == ["servers"] else {"servers": servers(), "projects": projects()}))
