"""Inside the Windows folder: size of the screen in use, and letters without serifs."""
import os, re, time
from pathlib import Path
from . import heroic, library, running, shelf
from .base import Bad, read, write

POLICY = r"Software\\Microsoft\\Windows\\CurrentVersion\\Policies\\Explorer"
DESK, SWAP = r"Control Panel\\Desktop", r"Software\\Wine\\Fonts\\Replacements"
LETTERS = ("Segoe UI", "Segoe UI Semibold")

def part(text, section):
    m = re.search(r"^\[" + re.escape(section) + r"\][^\n]*\n(?:#[^\n]*\n)*", text, re.M | re.I)
    if not m: return None
    end = re.search(r"^\[", text[m.end():], re.M)
    return m.end(), m.end() + end.start() if end else len(text)

def reg(text, section, name, new=None, drop=False):
    """reads a value, or returns the text with the value changed"""
    at = part(text, section)
    row = re.compile(r'^"' + re.escape(name) + r'"=([^\n]*)\n?', re.M | re.I)
    body = text[at[0]:at[1]] if at else ""
    if new is None and not drop:
        m = row.search(body); return m[1].strip() if m else ""
    if at is None: return text if drop else text.rstrip("\n") + f'\n\n[{section}] {int(time.time())}\n"{name}"={new}\n'
    body = row.sub("", body)
    return text[:at[0]] + ("" if drop else f'"{name}"={new}\n') + body + text[at[1]:]

def looks(prefix, dpi):
    t = read(prefix / "user.reg")
    return bool(t) and reg(t, DESK, "LogPixels").lower() == f"dword:{dpi:08x}" and reg(t, SWAP, LETTERS[0]) == '"Arial"'

def dress(f, on, dpi):
    t = read(f)
    if not t.startswith("WINE REGISTRY"): raise Bad("Start the game once, so its Windows folder is made")
    t = reg(t, DESK, "LogPixels", f"dword:{dpi:08x}", drop=not on)
    for name in LETTERS: t = reg(t, SWAP, name, '"Arial"' if on else '"Times New Roman"')
    write(f, t)

def no_tray(f):
    """without a tray on the desktop, Wine puts the icon of a launcher in a small white window of its own"""
    t = read(f)
    if t.startswith("WINE REGISTRY") and not reg(t, POLICY, "NoTrayItemsDisplay"): write(f, reg(t, POLICY, "NoTrayItemsDisplay", "dword:00000001"))

def look(app, on):
    if app[:4] == "own:":        # put in at every start
        with shelf.edit() as b:
            if app[4:] not in b: raise Bad("Unknown game")
            b[app[4:]]["look"] = on
        return {"done": True}
    if app[:7] == "heroic:":
        g = heroic.heroic_games(set(), 96).get(app); prefix = Path(g["prefix"]) if g and g["prefix"] else None
    else: prefix = next((p for lib in library.libraries() if (p := lib / "steamapps/compatdata" / app / "pfx").is_dir()), None) if app.isdigit() else None
    if not prefix: raise Bad("Start the game once, so its Windows folder is made")
    _, playing, folders = running.busy()
    if app in playing or os.path.realpath(prefix) in folders: raise Bad("The game is running. Close it first.")
    dress(prefix / "user.reg", on, round(library.scale() * 96))
    return {"done": True}
