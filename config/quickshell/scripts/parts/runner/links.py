"""Shortcuts that an installer left behind, and the programs they point to."""
from .. import shortcuts
from ..shortcuts import DULL, shortcut
from . import wine

def drive(layer): r = wine.room(layer); return r / "drive_c" if (r / "drive_c").is_dir() else r / "pfx/drive_c"
def unix(layer, w): return shortcuts.unix(drive(layer), w)
def links(layer): return shortcuts.links(drive(layer))

def programs(layer):
    out = {}
    for n in ("Program Files", "Program Files (x86)"):
        for f in (drive(layer) / n).glob("*/**/*.[eE][xX][eE]"): out[f] = 1
    for f in drive(layer).glob("users/*/AppData/Local/**/*.[eE][xX][eE]"):
        if "Temp" not in f.parts: out[f] = 1
    return out
