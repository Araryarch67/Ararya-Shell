"""What every part of Ararya Game uses: folders, where builds of Proton come from, and reading and writing files."""
import contextlib, json, os, re, subprocess, tempfile
from pathlib import Path

HOME = Path.home()
SELF = Path(__file__).resolve().parents[2] / "game.py"      # started again for a game of its own
CONF = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
CACHE = Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache") / "ararya/game"
PICS = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share") / "ararya/game/icons"
STEAM = next((p for p in (HOME / ".local/share/Steam", HOME / ".steam/steam") if (p / "config").is_dir()), HOME / ".local/share/Steam")
TOOLS = STEAM / "compatibilitytools.d"
GH = os.environ.get("ARARYA_GAME_GITHUB", "https://api.github.com")
DAWN = os.environ.get("ARARYA_GAME_DAWN", "https://dawn.wine/api/v1")
SOURCES = {
    "ge": {"name": "Proton-GE", "note": "The usual choice. Videos and fixes that Valve's Proton lacks.", "url": f"{GH}/repos/GloriousEggroll/proton-ge-custom/releases?per_page=12"},
    "dw": {"name": "DW-Proton", "note": "For anime and gacha games such as Wuthering Waves.", "url": f"{DAWN}/repos/dawn-winery/dwproton/releases?limit=12"},
    "cachyos": {"name": "Proton-CachyOS", "note": "Tuned for speed, with newer parts.", "url": f"{GH}/repos/CachyOS/proton-cachyos/releases?per_page=30"},
}
ADVICE = {"3513350": "dw"}         # games known to need a certain build
NOT_GAMES = re.compile(r"^(Proton\b|Steam Linux Runtime|Steamworks Common)")
BIG = 3_000_000_000

class Bad(Exception):
    pass

def run(*a, **k):
    return subprocess.run(a, capture_output=True, text=True, stdin=subprocess.DEVNULL, **k)

def say(**k):
    print(json.dumps(k), flush=True)

def write(path, text):
    """all or nothing, and with the rights the file had"""
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, new = tempfile.mkstemp(dir=path.parent, prefix="." + path.name)
    try:
        with os.fdopen(fd, "w", encoding="utf-8", errors="surrogateescape", newline="") as f: f.write(text)
        os.chmod(new, path.stat().st_mode & 0o777 if path.exists() else 0o644)
        os.replace(new, path)
    except BaseException:
        with contextlib.suppress(OSError): os.unlink(new)
        raise

def read(path):
    try: return path.read_bytes().decode("utf-8", "surrogateescape")
    except OSError: return ""
