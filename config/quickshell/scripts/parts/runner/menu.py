"""New programs, on the list and in the app menu."""
import contextlib, re, shutil, struct, subprocess, time
from pathlib import Path
import peek
from . import clicked, links, shelf
from .base import MENU

def adopt(layer, before, exes):
    """new shortcuts become programs in the menu here. Without shortcuts, the largest new program does"""
    new = []
    for f, t in links.links(layer).items():
        if before.get(f) == t or links.DULL.search(f.stem): continue
        with contextlib.suppress(OSError, ValueError, IndexError, struct.error):
            target, args, folder = links.shortcut(f.read_bytes()); exe = links.unix(layer, target)
            if exe and exe.suffix.lower() == ".exe" and exe.is_file(): new.append((f.stem, exe, args, links.unix(layer, folder) if folder else None))
    if not new:
        fresh = [f for f in links.programs(layer) if f not in exes and not links.DULL.search(f.stem)]
        for exe in sorted(fresh, key=lambda f: -f.stat().st_size)[:1]:
            name = exe.stem
            with contextlib.suppress(ValueError, OSError, struct.error): name = peek.windows(exe)["name"]
            new.append((name, exe, "", None))
    out = []
    for name, exe, args, folder in new:
        with shelf.edit() as b:
            old = next((k for k, g in b.items() if g.get("exe") == str(exe) and g.get("args", "") == args), "")
            k = old or next(x for n in range(1, 999) if (x := shelf.slug(name) + (f"-{n}" if n > 1 else "")) not in b)
            icon = b""
            with contextlib.suppress(ValueError, OSError, struct.error): icon = peek.windows(exe)["icon"]
            b[k] = b.get(k, {}) | dict(name=name[:80], kind="windows", exe=str(exe), args=args, folder=str(folder or exe.parent), layer=layer, icon=clicked.picture(k, icon), installed=True, menu=True, added=int(time.time())); g = b[k]
        menu(k, g)
        if k not in out: out.append(k)
    return out

def menu(k, g):
    f = MENU / f"ararya-run-{k}.desktop"
    if not g or not g.get("menu"): f.unlink(missing_ok=True)
    else:
        one = lambda s: re.sub(r"[\x00-\x1f]", " ", s).replace("\\", "\\\\")
        kind = {"windows": "Windows program", "mac": "macOS app"}.get(g["kind"], "Android app")
        sign = {"windows": "application-x-ms-dos-executable", "mac": "computer"}.get(g["kind"], "smartphone"); words = {"windows": "windows;exe;", "mac": "macos;dmg;"}.get(g["kind"], "android;apk;"); f.parent.mkdir(parents=True, exist_ok=True)
        f.write_text(f"[Desktop Entry]\nType=Application\nName={one(g['name'])}\nComment={kind}, opened by Ararya Runner\nExec=sh -c \"exec python3 -I ~/.config/quickshell/scripts/runner.py start {k}\"\nIcon={one(g.get('icon') or sign)}\nCategories=Utility;\nKeywords={words}\n" + (f"StartupWMClass={one(Path(g['exe']).name.lower())}\n" if g["kind"] == "windows" else ""))
    subprocess.run(["update-desktop-database", "-q", str(MENU)], capture_output=True) if shutil.which("update-desktop-database") else None
