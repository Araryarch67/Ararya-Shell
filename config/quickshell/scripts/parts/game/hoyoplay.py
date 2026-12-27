"""HoYoPlay itself: installing it and keeping it new, both from HoYoverse."""
import contextlib, json, os, re, shutil, signal, sys, tempfile, zipfile
from pathlib import Path
import peek
from . import found, loading, running, shelf
from .base import Bad, PICS, say

HOUSE = "hoyoverse.com"
SETUP = os.environ.get("ARARYA_GAME_HOYO", f"https://sg-public-api.{HOUSE}/event/download_porter/trace/hyp_global/hyphoyoverse/default")
FILE = PICS.parent / "HoYoPlay_setup.exe"
VERSION = re.compile(r"\d+(\.\d+){2,3}")

def order(v): return [int(n) for n in re.findall(r"\d+", v)]

def tidy():
    """the installer has done its work when nothing on the shelf points at it"""
    if FILE.exists() and not any(g["exe"] == str(FILE) for g in shelf.book().values()): FILE.unlink(missing_ok=True)

def setup():
    """fetches the installer and puts it on the shelf. You start it and agree to its terms yourself"""
    if any(n == "HoYoPlay" for n, _ in found.shops().values()): raise Bad("HoYoPlay is already here")
    if not shutil.which("umu-run"): raise Bad("umu-launcher is missing, see Tools")
    here = next((k for k, g in shelf.book().items() if g["exe"] == str(FILE)), "")
    if here and FILE.is_file(): return {"done": True, "id": "own:" + here}
    FILE.parent.mkdir(parents=True, exist_ok=True); part = FILE.with_name(".HoYoPlay_part.exe")
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))
    try:
        loading.load(SETUP, part, host=HOUSE)
        try: maker = peek.windows(part)["maker"]
        except (ValueError, IndexError, KeyError, OSError): maker = ""
        if not re.search(r"(?i)cognosphere|mihoyo|hoyoverse", maker): raise Bad("This is not the installer of HoYoPlay, so it was thrown away")
        part.replace(FILE)
    finally: part.unlink(missing_ok=True)
    return {"done": True, "id": "own:" + here} if here else shelf.add(str(FILE), "HoYoPlay")

def version(folder):
    """what starts: launcher.exe opens the folder of its own version"""
    with contextlib.suppress(OSError, ValueError, IndexError, KeyError):
        if VERSION.fullmatch(v := peek.windows(folder / "launcher.exe")["version"]): return v
    return ""

def offer(store):
    """the newest version that HoYoverse offered to this launcher, as it asked when it was last open"""
    out = {}
    for url in [u for u in store.rows if "/getLatestRelease?" in u]:
        with contextlib.suppress(ValueError, KeyError, TypeError, OSError, EOFError):
            d = json.loads(store.page(url))["data"]; v = d["package_version"]
            if d["has_update"] and VERSION.fullmatch(v) and order(v) > order(out.get("version", "0")): out = {"version": v, "url": d["package_url"], "size": int(d["package_size"]), "md5": d["package_md5"].lower()}
    return out

def update(app):
    """the new version next to the old one, which the launcher clears away itself at its next start"""
    from . import hoyo
    k = app[4:]; g = shelf.book().get(k) if app[:4] == "own:" else None
    if not g or found.shops().get(g["prefix"]) != ("HoYoPlay", app): raise Bad("HoYoPlay is not here")
    folder = Path(g["exe"]).parent; had = version(folder); new = hoyo.offered(Path(g["prefix"]) / "drive_c")
    if not new or had and order(new["version"]) <= order(had): raise Bad("HoYoPlay is up to date")
    def busy():
        if shelf.inside(Path(g["prefix"]), running.busy()[2]): raise Bad("Close HoYoPlay and its games first")
    busy()
    if not re.fullmatch(r"[0-9a-f]{32}", new["md5"]): raise Bad("The checksum is missing, so this was not installed")
    if shutil.disk_usage(folder).free < new["size"] * 4: raise Bad("Not enough space on the disk")
    room = Path(tempfile.mkdtemp(prefix=".ararya-", dir=folder)); signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))
    try:
        if loading.load(new["url"], room / "pack", new["size"], "md5", HOUSE) != new["md5"]: raise Bad("The file does not match its checksum, so it was not installed")
        say(step="open"); v = new["version"]
        try:
            with zipfile.ZipFile(room / "pack") as z:
                names = [n.replace("\\", "/") for n in z.namelist()]
                if any(n.startswith("/") or ".." in n.split("/") or ":" in n for n in names) or {f"{v}/launcher.exe", f"{v}/HYP.exe"} - set(names) or sum(i.file_size for i in z.infolist()) > 3_000_000_000: raise Bad("This is not an update of HoYoPlay")
                z.extractall(room / "in")
        except (zipfile.BadZipFile, EOFError): raise Bad("The file could not be unpacked")
        fresh = room / "in" / v; shutil.copy2(fresh / "launcher.exe", room / "launcher.exe")
        busy()          # it may have been opened during the download
        if (folder / v).exists(): (folder / v).rename(room / "half")
        fresh.rename(folder / v); (room / "launcher.exe").replace(folder / "launcher.exe")
    finally: shutil.rmtree(room, ignore_errors=True)
    return {"done": True, "version": v}
