"""GameMode and MangoHud."""
import os, re, shutil
from pathlib import Path
from . import frames
from .base import Bad, CONF, read, run, write

HUD = CONF / "MangoHud/MangoHud.conf"
MODE = CONF / "gamemode.ini"
SHOWN = {"fps": True, "frametime": True, "frame_timing": True, "gpu_stats": True, "cpu_stats": True, "gpu_temp": False, "cpu_temp": False, "gpu_power": False, "vram": False, "ram": False, "battery": False, "time": False, "gamemode": False, "resolution": False, "horizontal": False, "hud_compact": False}
VALUES = {"position": ("top-left", r"(top|bottom)-(left|center|right)|middle-(left|right)"), "font_size": ("24", r"\d{1,2}"), "fps_limit": ("0", r"\d{1,3}"), "background_alpha": ("0.5", r"0(\.\d+)?|1(\.0)?")}

def lines(text, key):
    return re.findall(rf"^[ \t]*{key}[ \t]*(?:=[ \t]*([^\n#]*))?(?:#[^\n]*)?$", text, re.M)

def hud():
    t = read(HUD); out = {}
    for k, on in SHOWN.items(): got = lines(t, k); out[k] = got[-1].strip() != "0" if got else on
    for k, (other, _) in VALUES.items(): got = lines(t, k); out[k] = got[-1].strip() if got and got[-1].strip() else other
    return out

def mangohud(new):
    t = read(HUD) or "# Written by Ararya Game. Lines of your own stay.\n"
    for k, v in new.items():
        if k in SHOWN: row = (k if v else f"{k}=0") if bool(v) != SHOWN[k] or SHOWN[k] else ""
        elif k in VALUES and re.fullmatch(VALUES[k][1], str(v)): row = f"{k}={v}"
        else: raise Bad("Unknown setting")
        t = re.sub(rf"^[ \t]*{k}[ \t]*(=[^\n]*|#[^\n]*)?(\n|\Z)", "", t, flags=re.M)
        if row: t = t.rstrip("\n") + f"\n{row}\n"
    write(HUD, t); return perf()

def option(section, key):
    m = re.search(rf"^\[{section}\][^\n]*\n(.*?)(?=^\[|\Z)", read(MODE), re.M | re.S)
    got = lines(m[1], key) if m else []
    return got[-1].strip() if got else ""

def governor():
    return read(Path("/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor")).strip()

def gamemode(new):
    t = read(MODE) or "; Written by Ararya Game. Lines of your own stay.\n"
    rows = {"speed": ("desiredgov", "" if new.get("speed") else governor() or "powersave"), "first": ("renice", "10" if new.get("first") else ""), "awake": ("inhibit_screensaver", "" if new.get("awake") else "0")}
    for k in new:
        if k not in rows: raise Bad("Unknown setting")
        key, v = rows[k]
        m = re.search(r"^\[general\][^\n]*\n", t, re.M)
        if not m: t = t.rstrip("\n") + "\n\n[general]\n"; m = re.search(r"^\[general\][^\n]*\n", t, re.M)
        end = re.search(r"^\[", t[m.end():], re.M); stop = m.end() + end.start() if end else len(t)
        body = re.sub(rf"^[ \t]*{key}[ \t]*=[^\n]*(\n|\Z)", "", t[m.end():stop], flags=re.M)
        t = t[:m.end()] + (f"{key}={v}\n" if v else "") + body + t[stop:]
    write(MODE, t); return perf()

def perf():
    import grp
    try: g = grp.getgrnam("gamemode"); member = g.gr_gid in os.getgroups() or os.environ.get("USER", "") in g.gr_mem
    except KeyError: member = True
    gov = option("general", "desiredgov")
    on = shutil.which("gamemoded") and "is active" in run("gamemoded", "-s", timeout=5).stdout
    return {"frames": {"chosen": frames.chosen(), "screen": frames.hz()}, "gamemode": {"have": bool(shutil.which("gamemoded")), "active": bool(on), "member": member, "speed": gov in ("", "performance"), "first": option("general", "renice") not in ("", "0"), "awake": option("general", "inhibit_screensaver") != "0"},
            "hud": {"have": bool(shutil.which("mangohud")), "try": bool(shutil.which("vkcube")), **hud()}}
