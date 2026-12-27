"""Games of Lutris."""
import contextlib, os, sqlite3, urllib.request
from pathlib import Path
from . import shelf
from .base import HOME

def lutris_games():
    out = {}; d = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share") / "lutris"
    if not (d / "pga.db").exists(): return out
    with contextlib.suppress(sqlite3.Error):
        db = sqlite3.connect(f"file:{urllib.parse.quote(str(d / 'pga.db'))}?mode=ro", uri=True, timeout=1)
        for i, slug, name, runner, folder, last, hours in db.execute("SELECT id, slug, name, runner, directory, lastplayed, playtime FROM games WHERE installed = 1"):
            if runner == "steam": continue          # already here
            cover = next((str(f) for at in (d / "coverart", Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache") / "lutris/coverart") for f in (at / f"{slug}.jpg", at / f"{slug}.png") if f.exists()), "")
            out[f"lutris:{i}"] = shelf.blank(id=f"lutris:{i}", name=name or slug or "Game", folder=folder or "", played=int(last or 0), minutes=int(float(hours or 0) * 60), cover=cover, **{"from": "Lutris"})
        db.close()
    return out
