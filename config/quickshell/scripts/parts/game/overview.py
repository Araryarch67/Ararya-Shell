"""Everything the window shows."""
import shutil
from pathlib import Path
from . import builds, consoles, discs, heroic, library, lutris, running, shelf
from .base import STEAM

def state():
    steam, playing, folders = running.busy(); dpi = round(library.scale() * 96)
    games, default, account = library.steam_games(playing, dpi)
    games = {**games, **shelf.own_games(folders, dpi), **heroic.heroic_games(folders, dpi), **lutris.lutris_games(), **consoles.sony_games()}
    return {"found": (STEAM / "config").is_dir(), "running": steam, "account": account, "default": default, "scale": dpi / 96, "consoles": consoles.consoles(), "folders": discs.sony()["folders"], "games": sorted(games.values(), key=lambda g: (-g["played"], g["name"].lower())), "tools": builds.installed(),
            "have": {"steam": bool(shutil.which("steam")), "heroic": bool(shutil.which("heroic") or shutil.which("heroic-games-launcher")), "lutris": bool(shutil.which("lutris")), "umu": bool(shutil.which("umu-run")), "aur": shutil.which("paru") or shutil.which("yay") or "", "gamemode": bool(shutil.which("gamemoderun")), "mangohud": bool(shutil.which("mangohud")), "nvidia": bool(shutil.which("prime-run")) and len(list(Path("/sys/class/drm").glob("renderD*") if Path("/sys/class/drm").is_dir() else [])) > 1}}
