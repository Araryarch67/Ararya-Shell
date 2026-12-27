"""Keeps what was chosen for a game, in the files of its own shop."""
import contextlib, re, shutil, time
from . import builds, heroic, library, running, shelf, starting, vdf, wine
from .base import Bad, read, run, STEAM, write

def save(changes, restart=False):
    """{"games": {appid: {"tool": name, "options": text}}, "default": name}"""
    games = dict(changes.get("games", {}))
    tools = {t["name"]: t for t in builds.installed()}; known = set(tools)
    for app, c in games.items():
        if not (app.isdigit() and app != "0" or app[:4] == "own:" and app[4:] in shelf.book() or re.fullmatch(r"heroic:[a-z]+:[\w.-]+", app)): raise Bad("Unknown game")
        if c.get("tool") and c["tool"] not in known: raise Bad(f"{c['tool']} is not installed")
        if re.search(r"[\0\r\n]", c.get("options") or ""): raise Bad("Launch options are one line")
        if app[:4] == "own:":
            try: starting.split_options(c.get("options") or "")
            except ValueError: raise Bad("A quotation mark is missing in the launch options")
    if changes.get("default") and changes["default"] not in known: raise Bad(f"{changes['default']} is not installed")
    others = {a: games.pop(a) for a in list(games) if not a.isdigit()}
    needs = bool(games) or "default" in changes
    steam, playing, _ = running.busy()
    if needs and not playing and steam and not restart: return {"ask": "steam"}
    for app, c in others.items():
        if app[:4] == "own:":
            with shelf.edit() as b: b[app[4:]].update({k: c[k] for k in ("tool", "options") if k in c})
        elif "tool" in c:
            heroic.heroic_save(app.split(":", 2)[2], tools.get(c["tool"]))
            if c["tool"]:
                with contextlib.suppress(Bad): wine.look(app, True)
    if not needs: return {"done": True, "restarted": False}
    if playing: raise Bad("A game is running. Close it first, then save.")
    if steam:
        run("steam", "-shutdown", timeout=30)
        for _ in range(60):
            if not running.busy()[0]: break
            time.sleep(0.5)
        else: raise Bad("Steam did not close. Close it yourself, then save again.")
    try:
        f = STEAM / "config/config.vdf"
        if "default" in changes or any("tool" in c for c in games.values()):
            t = vdf.parse(read(f)); m = vdf.dig(t, "InstallConfigStore", "Software", "Valve", "Steam", "CompatToolMapping", make=True)
            for app, c in (*games.items(), *([("0", {"tool": changes["default"]})] if "default" in changes else [])):
                if "tool" not in c: continue
                vdf.cut(m, app)
                if c["tool"]: m.append([app, [["name", c["tool"]], ["config", ""], ["priority", "75" if app == "0" else "250"]]])
            keep(f, t)
        if any("options" in c for c in games.values()):
            f = library.local()
            if not f: raise Bad("Sign in to Steam once, then try again")
            t = vdf.parse(read(f)); apps = vdf.dig(t, "UserLocalConfigStore", "Software", "Valve", "Steam", "apps", make=True)
            for app, c in games.items():
                if "options" not in c: continue
                a = vdf.dig(apps, app, make=True)
                if c["options"].strip(): vdf.put(a, "LaunchOptions", c["options"].strip())
                else: vdf.cut(a, "LaunchOptions")
            keep(f, t)
        # a game that gets its Windows from here also gets the size and letters that fit
        for app, c in games.items():
            if c.get("tool"):
                with contextlib.suppress(Bad): wine.look(app, True)
    finally:
        if steam: starting.start("steam")
    return {"done": True, "restarted": steam}

def keep(f, tree):
    old, first = f.with_name(f.name + ".before-ararya"), f.with_name(f.name + ".first-ararya")
    if not first.exists() and not old.exists(): shutil.copy2(f, first)       # how it was before Ararya ever touched it
    shutil.copy2(f, old)
    text = vdf.dump(tree)
    if vdf.parse(text) != tree: raise Bad("Steam's settings could not be written safely, so nothing was changed")
    write(f, text)
