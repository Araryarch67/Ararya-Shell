"""~/.config/ararya/dev.json: read, and changed by one at a time."""
import contextlib, fcntl, json, re
from .base import FILE, HOME, put, short, Stop

def load():
    try: c = json.loads(FILE.read_text())
    except FileNotFoundError: c = {}
    except ValueError: raise Stop(f"{short(FILE)} can not be read. Repair it or move it away")
    return {"parks": [str(HOME / "Sites")], "links": {}, "proxies": {}, "sites": {}, "php": "", "limits": {}, "xdebug": False, "auto": False, "ports": {}, "own": {}, "groups": {}, "cron": {}, "daily": False} | c

def save(c): put(FILE, json.dumps(c, indent=1) + "\n", 0o600)

@contextlib.contextmanager
def change():
    """Two commands at once must not lose each other's changes."""
    FILE.parent.mkdir(parents=True, exist_ok=True)
    with open(FILE.parent / ".dev.lock", "w") as f:
        fcntl.flock(f, fcntl.LOCK_EX); c = load(); yield c; save(c)

def clean(n):
    n = re.sub(r"[^a-z0-9-]+", "-", n.lower().removeprefix("www.")).strip("-")[:50]
    return n
