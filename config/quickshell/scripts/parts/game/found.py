"""Programs that an installer put into the Windows folder of a game you added, ready to be games of their own."""
import configparser, contextlib, re, shlex, struct
from pathlib import Path
from .. import shortcuts
from . import faces, hoyoplay, shelf
from .base import Bad

def picture(at, name):
    """the icon that Proton saved of a shortcut, the largest one"""
    c = configparser.RawConfigParser(strict=False)
    with contextlib.suppress(configparser.Error, OSError, UnicodeError):
        c.read(at / "proton_shortcuts" / f"{name}.desktop", encoding="utf-8"); stem = c.get("Desktop Entry", "Icon")
        if "/" not in stem: return str(max((at / "proton_shortcuts/icons").glob(f"*x*/apps/{glob(stem)}.png"), key=lambda f: int(f.parts[-3].split("x")[0]), default=""))
    return ""

def glob(s): return re.sub(r"([*?\[])", r"[\1]", s)

def inside(at):
    """{name: (program, its arguments)}, by the shortcuts"""
    out = {}
    for f in shortcuts.links(at):
        if f.stem in out or shortcuts.DULL.search(f.stem): continue
        with contextlib.suppress(OSError, ValueError, IndexError, struct.error):
            target, args, _ = shortcuts.shortcut(f.read_bytes()); exe = shortcuts.unix(at, target)
            if exe and exe.suffix.lower() == ".exe" and exe.is_file(): out[f.stem] = (exe, re.sub(r"[\x00-\x1f]", " ", args).strip())
    return out

LAUNCHERS = {"HoYoPlay"}          # known by name, also before the first game is in there

def launcher(at):
    """the program in there that starts the others, such as HoYoPlay: they are the same program with arguments"""
    all_ = inside(at); busy = {str(e) for e, a in all_.values() if a}
    return next((n for n, (e, a) in sorted(all_.items()) if not a and (str(e) in busy or n in LAUNCHERS)), "")

def shops():
    """launchers on the shelf. Each is a shop of its own: {Windows folder: (its name, its game id)}"""
    out = {}
    for k, g in shelf.book().items():
        if g["prefix"] in out or shelf.installer(g) or shelf.starts(g): continue
        at = Path(g["prefix"]) / "drive_c"; name = launcher(at) if at.is_dir() else ""
        if name and (g.get("link") == name or not g.get("link") and g["exe"] == str(inside(at)[name][0])): out[g["prefix"]] = (name, "own:" + k)
    return out

def follow():
    """a launcher takes the place of its installer, and what it installs comes to the shelf, both by themselves"""
    for k, g in shelf.book().items():
        at = Path(g["prefix"]) / "drive_c"
        if shelf.installer(g) and at.is_dir() and (n := launcher(at)) and n not in g.get("skip", []):
            with contextlib.suppress(Bad, OSError): take("own:" + k, n)
    hoyoplay.tidy(); homes = shops()
    for n in new() if homes else []:
        if n["prefix"] in homes:
            with contextlib.suppress(Bad, OSError): take(n["of"], n["name"])
    return homes

def new():
    """what is there and not on the shelf yet, once for every Windows folder"""
    out, homes = [], {}
    for k, g in shelf.book().items(): homes.setdefault(g["prefix"], []).append((k, g))
    for prefix, rows in homes.items():
        at = Path(prefix) / "drive_c"
        if not at.is_dir(): continue
        k, g = next((r for r in rows if shelf.installer(r[1])), rows[0])
        for name, (exe, args) in sorted(inside(at).items(), key=lambda x: (bool(x[1][1]), x[0].lower())):      # a launcher before what it starts
            if any(name == r.get("link") or name in r.get("skip", []) or r["exe"] == str(exe) and not args and not r.get("link") for _, r in rows): continue
            out.append({"of": "own:" + k, "name": name, "prefix": prefix, "icon": picture(at, name), "instead": shelf.installer(g) and not args, "from": g["name"]})
    return out

def take(app, name=""):
    """onto the shelf, one or everything that is new. What needs no arguments, such as a launcher, takes the place of its installer; the games it starts stand beside it"""
    if not name:
        rows = [n for n in new() if n["of"] == app]
        if not rows: raise Bad("Nothing new in there")
        return [take(n["of"], n["name"]) for n in rows][0]
    g = shelf.book().get(app[4:]) if app[:4] == "own:" else None
    if not g: raise Bad("Unknown game")
    at = Path(g["prefix"]) / "drive_c"; hit = inside(at).get(name)
    if not hit: raise Bad("This program is not there any more")
    exe, args = hit
    # Windows has its own rules for quotation marks, and a backslash is only a letter
    args = " ".join(shlex.quote(a.replace('"', "")) for a in re.findall(r'(?:"[^"]*"|[^\s"])+', args))
    with shelf.edit() as b:
        if app[4:] not in b: raise Bad("Unknown game")
        old = b[app[4:]]
        if had := next((x for x, o in b.items() if o["prefix"] == old["prefix"] and o.get("link") == name), ""): return {"done": True, "id": "own:" + had}
        k = app[4:] if shelf.installer(old) and not args else shelf.free(name, b)
        b[k] = {**(old if k == app[4:] else {"prefix": old["prefix"], "tool": old.get("tool", ""), "options": "", "look": old.get("look", True)}), "name": name[:80], "exe": str(exe), "link": name, "starts": bool(args)}
        if args: b[k]["options"] = (b[k].get("options", "") + " " + args).strip()
    shown = picture(at, name); png = Path(shown).read_bytes() if shown else faces.icon(exe)
    pic = faces.keep("own:" + k, png)
    with shelf.edit() as b:
        if k in b: b[k]["icon"] = pic
    return {"done": True, "id": "own:" + k}

def skip(app, name):
    with shelf.edit() as b:
        if app[4:] not in b: raise Bad("Unknown game")
        b[app[4:]]["skip"] = sorted({*b[app[4:]].get("skip", []), name})
    return {"done": True}
