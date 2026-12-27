"""What every part of the assistant uses: folders, and running a program for its words."""
import os, subprocess
from pathlib import Path

HOME, HERE = Path.home(), Path(__file__).resolve().parents[2]
CONF = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
STATE = Path(os.environ.get("XDG_STATE_HOME") or HOME / ".local/state") / "ararya"
RUN = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}") / f"ararya-assist-{os.getuid()}"
API = os.environ.get("ARARYA_GEMINI", "https://generativelanguage.googleapis.com/v1beta/")
MOST = 9000          # characters of one answer from a tool

def sh(*a, t=10):
    try: r = subprocess.run(a, capture_output=True, text=True, errors="replace", timeout=t, stdin=subprocess.DEVNULL, env=dict(os.environ, LC_ALL="C.UTF-8", SYSTEMD_COLORS="0", NO_COLOR="1")); return (r.stdout + r.stderr).strip()
    except FileNotFoundError: return f"({a[0]} is not installed)"
    except (OSError, subprocess.TimeoutExpired): return f"({a[0]} gave no answer)"

def text(p, n=200_000):
    try:
        with open(p, "rb") as f: f.seek(0, 2); f.seek(max(0, f.tell() - n)); return f.read().decode(errors="replace")
    except OSError: return ""

def tail(s, n): return "\n".join(s.splitlines()[-n:])
