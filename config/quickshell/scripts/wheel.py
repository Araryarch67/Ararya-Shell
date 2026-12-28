#!/usr/bin/env python3
"""Does a click with the wheel paste the text you selected last? wheel.py state | on | off | start
Hyprland reads the answer from hypr/wheel-data.lua (parts/input/mouse.lua). GTK and Firefox have switches of their own, which follow."""
import json, os, subprocess, sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import firefox

DATA = Path(os.environ.get("ARARYA_HYPR") or Path.home() / ".config/hypr") / "wheel-data.lua"
def run(*a):
    try: subprocess.run(a, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=15)
    except (OSError, subprocess.TimeoutExpired): pass


def state():
    try: return "paste = true" in DATA.read_text()
    except OSError: return False


def tell(paste):
    run("gsettings", "set", "org.gnome.desktop.interface", "gtk-enable-primary-paste", "true" if paste else "false")
    firefox.wheel(paste)


def choose(paste):
    DATA.parent.mkdir(parents=True, exist_ok=True)
    DATA.write_text(f"-- Written by Ararya Shell: Settings > Date and system > Mouse\nreturn {{ paste = {'true' if paste else 'false'} }}\n")
    run("hyprctl", "reload"); tell(paste)


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "state"
    if what in ("on", "off"): choose(what == "on")
    elif what == "start": tell(state())
    elif what != "state": sys.exit("There is: state, on, off, start")
    print(json.dumps({"paste": state()}))
