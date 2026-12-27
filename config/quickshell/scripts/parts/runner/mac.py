"""macOS programs, as far as Darling gets."""
import contextlib, os, re, shutil, subprocess, tempfile, time
from pathlib import Path
import peek
from . import menu, shelf, status, windows, wine
from .base import Bad, HOME, lacking, ROOT, RUN, tell

def darling(*a): return ["darling", "shell", *a]
def there(p): return "/Volumes/SystemRoot" + str(p)
def mac_env(k): return os.environ | {"DPREFIX": str(wine.room("mac")), "ARARYA_RUN": k}
def mac_apps(): return set(wine.room("mac").glob("Applications/*.app"))

def work_mac(k, g, setup):
    if lacking("mac"): raise Bad("Darling is not installed yet")
    f = RUN / f"{k}.log"; ROOT.mkdir(parents=True, exist_ok=True); p = Path(g["exe"])
    with open(f, "ab") as log:
        if setup:
            status.put(k, step="install", words="Copying the app out of the disk image" if g["app"] else "Installing. The first time also sets up a small macOS"); new = []
            if g["app"]:
                at = ROOT / "apps" / k; part = at.with_name(k + ".part"); shutil.rmtree(part, ignore_errors=True); part.mkdir(parents=True)
                try:
                    top = peek.unpack(p, g["app"], part)
                    if not (top / "Contents/MacOS" / g["run"]).is_file(): raise ValueError
                    shutil.rmtree(at, ignore_errors=True); at.mkdir(); shutil.move(top, at / top.name)
                except (ValueError, OSError, subprocess.SubprocessError): raise Bad("The app could not be copied out of the disk image. Is the disk full, or the download broken?")
                finally: shutil.rmtree(part, ignore_errors=True)
                new = [(g["name"], at / top.name / "Contents/MacOS" / g["run"], g.get("icon", ""))]
            else:
                with tempfile.TemporaryDirectory(prefix="ararya-") as t:
                    if p.suffix.lower() == ".dmg": disk, _ = peek.inside(p, t); peek.seven("x", "-y", "-p-", f"-o{t}/out", str(disk), g["pkg"]); p = Path(t) / "out" / g["pkg"]
                    before = mac_apps(); code = windows.ran(k, darling("installer", "-pkg", there(p), "-target", "/"), mac_env(k), log, HOME)
                if code: raise Bad("Darling could not install it")
                for a in mac_apps() - before:
                    with contextlib.suppress(Exception):
                        import plistlib; d = plistlib.loads((a / "Contents/Info.plist").read_bytes()); new.append((d.get("CFBundleName") or a.stem, a / "Contents/MacOS" / Path(d["CFBundleExecutable"]).name, ""))
            ids = []
            for name, exe, icon in new:
                x = k if g["app"] else shelf.slug(name)
                with shelf.edit() as b: b[x] = b.get(x, {}) | dict(name=str(name)[:80], kind="mac", exe=str(exe), folder=str(exe.parents[3]), layer="mac", icon=icon, installed=True, menu=True, added=int(time.time())); row = b[x]
                menu.menu(x, row); ids.append(x)
            words = f"{new[0][0]} is in your app menu now" if len(new) == 1 else "Installed. Commands it brought work in: darling shell" if not new else f"{len(new)} apps are in your app menu now"
            status.put(k, step="done", words=words, new=ids, end=time.time()); return tell("Installed", words, g.get("icon", ""))
        if not wine.room("mac").exists(): status.put(k, words="Setting up a small macOS. Only this once")
        t = time.time(); status.put(k, step="run", words="Running"); code = windows.ran(k, darling(there(p)), mac_env(k), log, HOME); took = time.time() - t
    with shelf.edit() as b:
        if k in b: b[k]["played"] = int(time.time())
    if status.status(k).get("stopped") or not code: return status.put(k, step="done", words="Closed", end=time.time())
    said = f.read_text(errors="replace")[-200_000:]; m = re.search(r"Library not loaded: (\S+)", said)
    words = "Darling is not set up right: its launcher needs to belong to root. Install darling-bin again" if "setuid" in said else f"It needs {Path(m[1]).name}, a part of macOS that Darling does not have yet" if m else "It did not open. Darling can not run most apps with windows yet" if took < 30 else f"It stopped with an error ({code})"
    status.put(k, step="failed", words=words, part=None, end=time.time()); tell(g["name"], words)
