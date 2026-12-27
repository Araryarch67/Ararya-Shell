"""systemd of the user: what runs, and how a service is written."""
import contextlib, socket
from .base import MINE, run

def user(*a, t=60): return run("systemctl", "--user", *a, t=t)

def active(*units):
    if not units: return []
    out = user("is-active", *units)[1].splitlines()
    return [u for u, s in zip(units, out) if s.strip() in ("active", "activating", "reloading")]

def listens(port):
    for fam, at in ((socket.AF_INET, "127.0.0.1"), (socket.AF_INET6, "::1")):
        with contextlib.suppress(OSError), socket.socket(fam) as s:
            s.settimeout(.3)
            if s.connect_ex((at, port)) == 0: return True
    return False

def unit(n, what): return f"ararya-dev-run-{n}.{what}.service"

def service(words, start, more="", want=True):
    return "\n".join([MINE, "[Unit]", f"Description=Ararya Dev: {words}", "", "[Service]", f"ExecStart={start}", "RuntimeDirectory=ararya-dev", "RuntimeDirectoryMode=0700", "RuntimeDirectoryPreserve=yes", "Restart=on-failure", "RestartSec=2", *([more] if more else []), "", "[Install]", "WantedBy=default.target", ""])

def sd(*a): return " ".join('"' + str(x).replace("%", "%%").replace("\\", "\\\\").replace('"', '\\"').replace("$", "$$") + '"' for x in a)
