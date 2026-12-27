"""Everything the window shows."""
import shutil
from pathlib import Path
from . import anime, boost, builds, consoles, discs, faces, found, heroic, hoyo, library, lutris, running, shelf
from .base import STEAM

def state():
    steam, playing, folders = running.busy(); dpi = round(library.scale() * 96)
    games, default, account = library.steam_games(playing, dpi)
    homes = found.follow()
    games = {**games, **shelf.own_games(folders, dpi, homes), **heroic.heroic_games(folders, dpi), **lutris.lutris_games(), **consoles.sony_games()}
    tools = builds.installed(); dw = anime.sort(games, tools); more = hoyo.paint(games, homes); faces.dress(games)
    off = shelf.table(boost.OFF)
    for i, g in games.items(): g["boost"] = not off.get(i)
    return {"new": found.new(), "launchers": [{"name": n, "id": i, "icon": games[i]["cover"] if i in games else "", **more.get(i, {})} for n, i in homes.values()], "dw": dw, "boost": not off.get("all"), "found": (STEAM / "config").is_dir(), "running": steam, "account": account, "default": default, "scale": dpi / 96, "consoles": consoles.consoles(), "folders": discs.sony()["folders"], "games": sorted(games.values(), key=lambda g: (-g["played"], g["name"].lower())), "tools": tools,
            "have": {"steam": bool(shutil.which("steam")), "heroic": bool(shutil.which("heroic") or shutil.which("heroic-games-launcher")), "lutris": bool(shutil.which("lutris")), "umu": bool(shutil.which("umu-run")), "aur": shutil.which("paru") or shutil.which("yay") or "", "gamemode": bool(shutil.which("gamemoderun")), "mangohud": bool(shutil.which("mangohud")), "nvidia": bool(shutil.which("prime-run")) and len(list(Path("/sys/class/drm").glob("renderD*") if Path("/sys/class/drm").is_dir() else [])) > 1}}
