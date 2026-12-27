"""Everything the window shows."""
import contextlib, shutil
from pathlib import Path
import game
from . import choices, shelf, ways
from .base import ROOT

def phones():
    import emu; out = []
    for f in sorted(emu.ROOT.glob("*/machine.json")):
        with contextlib.suppress(OSError, ValueError, emu.Stop):
            m = emu.read(f.parent.name)
            if m["kind"] == "android": out.append({"name": f.parent.name, "api": float(m["api"]), "on": bool(emu.droid().alive(f.parent.name))})
    return sorted(out, key=lambda m: not m["on"])

def listing():
    rows = [dict(g, id=k, missing=not Path(g["exe"]).exists() if g["kind"] != "android" else g["machine"] not in {m["name"] for m in phones()}) for k, g in shelf.book().items()]
    return dict(programs=sorted(rows, key=lambda g: (-g.get("played", 0), g["name"].lower())), ways=ways.ways(), helper=ways.helper(), direct=ways.direct() and not (ROOT / "nodx").exists(), tricks=bool(shutil.which("winetricks")), phones=phones(), default=choices.default(), scale=round(game.scale() * 100), look=not (ROOT / "small").exists(),
        rooms={r: (ROOT / r / ("user.reg" if r != "mac" else "")).exists() for r in ("wine", "proton", "mac")})
