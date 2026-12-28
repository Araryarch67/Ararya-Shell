#!/usr/bin/env python3
"""The look of Windows programs outside of Ararya Game: Roblox Studio, Ararya Runner and plain Wine. Their windows, menus and file
dialogs take the colors and the font of the shell, with the settings that Windows has for this.
  winlook.py on [FONT]     and again after every change of the colors
  winlook.py off           as it was before
Nothing is loaded into a program. While one of them runs, its folder is left alone, and gets the look once it has ended."""
import fcntl, json, os, select, subprocess, sys, time
from pathlib import Path

HERE = Path(__file__).resolve().parent; sys.path.insert(0, str(HERE))
from parts.game.wine import part, reg

HOME = Path.home(); DATA = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share")
COLORS, METRICS = r"Control Panel\\Colors", r"Control Panel\\Desktop\\WindowMetrics"
THEME, SUBST = r"Software\\Microsoft\\Windows\\CurrentVersion\\ThemeManager", r"Software\\Microsoft\\Windows NT\\CurrentVersion\\FontSubstitutes"
SMOOTH = [("u", r"Control Panel\\Desktop", n, v) for n, v in (("FontSmoothing", '"2"'), ("FontSmoothingType", "dword:00000001"), ("FontSmoothingGamma", "dword:00000578"), ("FontSmoothingOrientation", "dword:00000001"))]
FONTS = ("CaptionFont", "SmCaptionFont", "MenuFont", "MessageFont", "StatusFont", "IconFont"); DIALOG = ("MS Shell Dlg", "MS Shell Dlg 2")


def folders():
    vinegar = HOME / ".var/app/org.vinegarhq.Vinegar/data/vinegar/prefixes"
    l = [*vinegar.glob("*"), Path(os.environ.get("WINEPREFIX") or HOME / ".wine"), *(DATA / "ararya/runner").glob("*"), *(DATA / "ararya/runner").glob("*/pfx")]
    return list(dict.fromkeys(Path(os.path.realpath(p)) for p in l if (p / "user.reg").is_file() and (p / "system.reg").is_file()))
def server(p):
    """the wineserver of this folder, which would write over what is changed here"""
    s = p.stat(); name = f"server-{s.st_dev:x}-{s.st_ino:x}"
    for d in Path("/proc").iterdir():
        try:
            if d.name.isdigit() and os.path.basename(os.readlink(d / "cwd")) == name: return int(d.name)
        except OSError: pass


def rgb(c): return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5))
def palette(c):
    """name in Windows: color. Lines have one quiet color on both sides, so nothing looks raised"""
    bg, card, face, line, text, dim, accent, on = (c[k] for k in ("bg", "container", "surface", "hover", "text", "dim", "accent", "accentText"))
    out = {bg: "ButtonFace MenuBar Scrollbar AppWorkSpace ActiveTitle InactiveTitle GradientActiveTitle GradientInactiveTitle ActiveBorder InactiveBorder Background ButtonDkShadow",
        card: "Window Menu InfoWindow", line: "ButtonHilight ButtonLight ButtonShadow WindowFrame", face: "ButtonAlternateFace", text: "WindowText ButtonText MenuText InfoText TitleText",
        dim: "GrayText InactiveTitleText", accent: "Hilight MenuHilight HotTrackingColor ButtonAlternativeFace", on: "HilightText"}
    return [(n, '"%d %d %d"' % rgb(k)) for k, l in out.items() for n in l.split()]
def logfont(old, name):
    """the same size and weight, in another font"""
    b = bytearray(int(x, 16) for x in old.removeprefix("hex:").replace("\\", "").replace("\n", "").replace(" ", "").split(",") if x)
    if len(b) != 92: return None
    b[28:92] = name[:31].encode("utf-16-le").ljust(64, b"\0"); return "hex:" + ",".join(f"{x:02x}" for x in b)
def called(font):
    """Wine knows a font with changing weight by the name of its first weight: Space Grotesk Light"""
    if not font: return ""
    try: l = subprocess.run(["fc-list", f":family={font}", "family", "variable"], capture_output=True, text=True, timeout=10).stdout.splitlines()
    except (OSError, subprocess.TimeoutExpired): return ""
    one = next((x for x in l if x.endswith("variable=True")), l[0] if l else ""); return one.split(":")[0].split(",")[-1].strip()
def whole(text): return text.replace("\\\n  ", "")          # long values are on several lines


def change(p, on, font, colors):
    keep = p / ".ararya-look.json"; user, system = p / "user.reg", p / "system.reg"
    try: was = json.loads(keep.read_text())
    except (OSError, ValueError): was = None
    if not on and was is None: return
    u, s = (whole(f.read_text(errors="surrogateescape")) for f in (user, system))
    if not (u.startswith("WINE REGISTRY") and s.startswith("WINE REGISTRY")): return
    want = [("u", COLORS, n, v) for n, v in palette(colors)] + [("u", THEME, "ThemeActive", '"0"')] + SMOOTH
    if font: want += [("u", METRICS, n, v) for n in FONTS if (v := logfont(reg(u, METRICS, n), font))] + [("s", SUBST, n, f'"{font}"') for n in DIALOG]
    text = {"u": u, "s": s}
    if on:
        was = was or []; known = {(a, b, c) for a, b, c, _ in was}
        was += [[a, b, c, reg(text[a], b, c)] for a, b, c, _ in want if (a, b, c) not in known]
    else: want = was
    for a, b, c, v in want: text[a] = reg(text[a], b, c, v or None, drop=not v)
    if (text["u"], text["s"]) == (u, s) and keep.exists() == on: return
    if on: keep.write_text(json.dumps(was))
    for f, old, new in ((user, u, text["u"]), (system, s, text["s"])):
        if new == old: continue
        t = f.with_name(f.name + ".ararya"); t.write_text(new, errors="surrogateescape"); t.chmod(f.stat().st_mode & 0o777); t.replace(f)
    if not on: keep.unlink()


def main():
    if sys.argv[1:2] not in (["on"], ["off"]): sys.exit(__doc__)
    on, font = sys.argv[1] == "on", (sys.argv[2:] or [""])[0].replace('"', "").replace("\\", ""); font = called(font)
    run = Path(os.environ.get("XDG_RUNTIME_DIR") or "/tmp") / "ararya-winlook"; order = f"{on}\n{font}\n{time.time_ns()}"
    run.write_text(order)                                   # the newest order is the one that counts
    with open(f"{run}.lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX); done = set()
        while run.read_text() == order:
            busy = []
            for p in folders():
                if p in done: continue
                if pid := server(p): busy.append(pid); continue
                try: change(p, on, font, json.loads(Path(os.environ.get("ARARYA_COLORS") or HERE.parent / "colors.json").read_text()))
                except (OSError, ValueError, KeyError) as e: print(f"{p}: {e}", file=sys.stderr)
                done.add(p)
            if not busy or "--now" in sys.argv: return
            fds = []
            for pid in busy:
                try: fds.append(os.pidfd_open(pid))
                except OSError: pass
            select.select(fds, [], [], 30 if fds else 1); [os.close(f) for f in fds]; time.sleep(.5)


if __name__ == "__main__": main()
