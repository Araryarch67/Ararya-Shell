#!/usr/bin/env python3
"""Folders full of packages and build results that can be made again (JSON).
  clean.py list             looks, changes nothing
  clean.py remove PATH...   deletes for good, after checking every path again
A name alone is never enough: the project file has to be next to it, and git must not know anything inside.
"""
import json, os, shutil, stat, subprocess, sys, time
from pathlib import Path

HOME = Path.home()
JS = ("package.json",)
GRADLE = ("build.gradle", "build.gradle.kts", "settings.gradle", "settings.gradle.kts")
PY = ("requirements.txt", "pyproject.toml", "Pipfile", "setup.py", "environment.yml")
# name: [(project files, what it is, how it comes back, name also used for real sources)]
RULES = {
    "node_modules": [(JS, "Node packages", "", False)],
    "target": [(("Cargo.toml",), "Rust build", "cargo build", False)],
    ".venv": [(PY, "Python packages", "Make the environment again", False)], "venv": [(PY, "Python packages", "Make the environment again", False)],
    "vendor": [(("composer.json",), "PHP packages", "composer install", True)],
    "Pods": [(("Podfile",), "iOS packages", "pod install", True)],
    ".dart_tool": [(("pubspec.yaml",), "Dart build", "flutter pub get", False)],
    "build": [(("pubspec.yaml",), "Flutter build", "flutter build", True), (GRADLE, "Gradle build", "gradle build", True)],
    ".gradle": [(GRADLE, "Gradle cache", "gradle build", False)],
} | {n: [(JS, "Web build", "Next build or dev run", False)] for n in (".next", ".nuxt", ".svelte-kit", ".turbo", ".parcel-cache", ".angular")}
# downloads that the tools fetch again: folder, name, programs that must not be running
CACHES = [(".npm/_cacache", "npm", ("npm", "npx")), (".cache/yarn", "Yarn", ("yarn",)), (".local/share/pnpm/store", "pnpm", ("pnpm",)), (".bun/install/cache", "Bun", ("bun",)),
    (".cargo/registry", "Cargo", ("cargo", "rustc")), (".cargo/git", "Cargo, from git", ("cargo", "rustc")), (".cache/go-build", "Go builds", ("go",)), ("go/pkg/mod", "Go modules", ("go", "gopls")),
    (".cache/pip", "pip", ("pip", "pip3")), (".cache/uv", "uv", ("uv", "uvx")), (".gradle/caches", "Gradle", ("gradle", "java")), (".pub-cache/hosted", "Dart and Flutter", ("dart", "flutter", "ninja"))]
# with one of these at work anywhere in the project, all of it is left alone
BUILDERS = {"ninja", "cmake", "make", "gradle", "java", "dart", "flutter", "node", "bun", "deno", "npm", "pnpm", "yarn", "cargo", "rustc", "composer", "php", "pod", "python", "python3", "pip", "uv"}
SKIP = {"Downloads", "Pictures", "Videos", "Music", "Games", "VMs", "snap"}


def git(at, *a):
    env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
    return subprocess.run(["git", "-C", str(at), "-c", "core.fsmonitor=false", *a], capture_output=True, text=True, timeout=20, env=env)


def rule(p):
    """What this folder is, or nothing when it is not clearly safe."""
    if p.name not in RULES or p.is_symlink() or not p.is_dir() or p.resolve() != p or not p.is_relative_to(HOME): return None
    home = p.parent
    hit = next((r for r in RULES[p.name] if any((home / f).is_file() for f in r[0])), None)
    if not hit or home == HOME or p.stat().st_uid != os.getuid(): return None
    if p.name in (".venv", "venv") and not (p / "pyvenv.cfg").is_file(): return None
    try:
        inside = git(home, "rev-parse", "--is-inside-work-tree").stdout.strip() == "true"
        if inside:
            known = git(home, "ls-files", "-z", "--", p.name)
            if known.returncode or known.stdout: return None
        elif any((q / ".git").exists() for q in p.parents if q.is_relative_to(HOME)): return None      # git could not tell
        if hit[3] and (not inside or git(home, "check-ignore", "-q", p.name).returncode): return None
    except (OSError, subprocess.SubprocessError): return None
    back = hit[2]
    if p.name == "node_modules": back = next((c for f, c in (("pnpm-lock.yaml", "pnpm install"), ("yarn.lock", "yarn install"), ("bun.lock", "bun install"), ("bun.lockb", "bun install")) if (home / f).exists()), "npm install")
    return {"what": hit[1], "back": back}


def measure(p):
    """Bytes that really come free. Files shared with somewhere else by hard links do not count. None: leave it alone."""
    size, links, dev, todo = 0, {}, p.stat().st_dev, [p]
    while todo:
        try: kids = list(os.scandir(todo.pop()))
        except OSError: continue
        for e in kids:
            try: s = e.stat(follow_symlinks=False)
            except OSError: continue
            if e.name == ".git" and p.name in RULES: return None         # somebody's repository in there
            if s.st_dev != dev and not stat.S_ISDIR(s.st_mode): return None
            if stat.S_ISDIR(s.st_mode):
                if os.path.ismount(e.path): return None
                todo.append(e.path)
            elif s.st_nlink > 1:
                n = links[s.st_ino] = links.get(s.st_ino, 0) + 1
                if n == s.st_nlink: size += s.st_blocks * 512
            else: size += s.st_blocks * 512
    return size


def running():
    out = []
    for d in Path("/proc").iterdir():
        if not d.name.isdigit(): continue
        try:
            args = (d / "cmdline").read_bytes().decode(errors="replace").split("\0")
            out.append((args, os.readlink(d / "exe"), os.readlink(d / "cwd"), (d / "comm").read_text().strip()))
        except OSError: pass
    return out


def used(p, procs, tools=()):
    """Is a program at work here? For a project that counts for all of its folders at once."""
    home = str(p.parent) + "/"
    tops = (str(p) + "/",) if tools else tuple(home + n + "/" for n in RULES)
    names = () if tools else tuple(n + "/" for n in RULES)
    for args, exe, cwd, name in procs:
        own = os.path.basename(args[0]).split(" ")[0] if args else ""     # Node and Dart give their main thread another name
        kinds = {name.split(":")[0], own, os.path.basename(exe)}
        if tools and kinds & set(tools): return own or name
        if not tools and kinds & BUILDERS and (cwd + "/").startswith(home): return own or name
        if exe.startswith(tops) or (cwd + "/").startswith(tops): return own or name
        for a in args[:6]:
            if a.startswith(tops) or names and cwd + "/" == home and a.removeprefix("./").startswith(names): return own or name
    return ""


def folders():
    def walk(d, deep):
        try: kids = [e for e in os.scandir(d) if e.is_dir(follow_symlinks=False)]
        except OSError: return
        if (Path(d) / "bin/flutter").exists(): return                    # the SDK itself, not a project
        for k in kids:
            if k.name in RULES:
                r = rule(Path(k.path))
                if r: yield Path(k.path), r; continue
            if deep and not k.name.startswith(".") and k.name not in SKIP and k.name not in ("node_modules", "venv"): yield from walk(k.path, deep - 1)
    yield from walk(HOME, 7)


def touched(at):
    return int(max((q.stat().st_mtime for q in (at, at / ".git/index", at / "src", at / "package.json", at / "Cargo.toml") if q.exists()), default=0))


def listing():
    procs, out = running(), []
    for p, r in folders():
        size = measure(p)
        if size is None or size < 1_000_000: continue
        at = p.parent
        out.append(r | {"path": str(p), "name": at.name, "short": "~/" + str(p.relative_to(HOME)), "size": size, "time": touched(at), "used": used(p, procs), "cache": False})
    for f, name, tools in CACHES:
        p = HOME / f
        if p.is_dir() and p.resolve() == p:
            size = measure(p)
            if size and size > 1_000_000:
                out.append({"path": str(p), "name": name, "short": "~/" + f, "size": size, "time": 0, "used": used(p, procs, tools), "cache": True, "what": "Downloads", "back": "Fetched again when needed"})
    return sorted(out, key=lambda i: -i["size"])


def wipe(p):
    def open_up(f, at, _):       # Go keeps its modules read-only
        if not Path(at).is_relative_to(p): raise
        for q in (os.path.dirname(at), at):
            if Path(q).is_relative_to(p) and not os.path.islink(q) and os.path.isdir(q): os.chmod(q, 0o700)
        if f in (os.unlink, os.rmdir): f(at)
        elif os.path.isdir(at) and not os.path.islink(at): shutil.rmtree(at)
    shutil.rmtree(p, onexc=open_up)


def remove(paths):
    freed, bad, procs = 0, [], running()
    for s in paths:
        p = Path(s); short = "~/" + str(p.relative_to(HOME)) if p.is_relative_to(HOME) else s
        cache = next((c for c in CACHES if HOME / c[0] == p), None)
        if not (cache and p.is_dir() and p.resolve() == p) and not rule(p): bad.append(f"{short} is not something to clean"); continue
        who = used(p, procs, cache[2] if cache else ())
        if who: bad.append(f"{short} is in use by {who}"); continue
        size = measure(p)
        if size is None: bad.append(f"{short} holds something of its own"); continue
        try: wipe(p); freed += size
        except OSError as e: bad.append(f"{short}: {e.strerror}")
    return {"done": True, "freed": freed, "error": ". ".join(bad)}


if __name__ == "__main__":
    if sys.argv[1:] == ["list"]: print(json.dumps(listing()))
    elif sys.argv[1:2] == ["remove"] and len(sys.argv) > 2: print(json.dumps(remove(sys.argv[2:])))
    else: sys.exit(__doc__)
