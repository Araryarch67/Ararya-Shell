#!/usr/bin/env python3
"""Looks for the boot menu (rEFInd) and the start animation (Plymouth), with Rara.
  boot.py make FOLDER     draws both themes: FOLDER/refind and FOLDER/plymouth
  boot.py put FOLDER      uses them, as root. Plymouth has to be installed. What it changes is copied to *.before-ararya first
  boot.py undo            puts the files back as they were, as root
Pictures are drawn with rsvg-convert."""
import json, math, os, re, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parent.parent
# the colors of the shell; the soft shapes and the white icons come from Material3-Boot by ScriptingCoral (Apache-2.0)
C = {"night": "#0a0d14", "shape": "#1f3a5f", "rose": "#9fc6ff", "white": "#fafafa", "dim": "#8a92a3"}
def colors():
    try: got = json.loads(Path(os.environ.get("ARARYA_COLORS") or HERE / "colors.json").read_text())
    except (OSError, ValueError): return
    for k, n in (("night", "barBg"), ("shape", "primaryContainer"), ("rose", "accent"), ("dim", "dim")):
        if re.fullmatch(r"#[0-9a-fA-F]{6}", str(got.get(n))): C[k] = got[n]
def screen():
    """the size of the built-in screen, else of the first one: the boot menu stretches its picture"""
    for f in sorted(Path("/sys/class/drm").glob("card*-*/modes"), key=lambda p: ("eDP" not in str(p), str(p))):
        try: m = re.match(r"(\d+)x(\d+)", f.read_text())
        except OSError: continue
        if m and int(m[1]) >= 800: return int(m[1]), int(m[2])
    return 1920, 1080
W, H = screen(); H, W = 1600, round(W * 1600 / H)      # drawn on 1600 lines, whatever the shape
LOGO = "M11.39 0C10.376 2.487 9.764 4.115 8.635 6.527c.693.734 1.543 1.589 2.923 2.554-1.484-.61-2.496-1.224-3.252-1.86C6.86 10.237 4.596 14.533 0 22.79c3.612-2.085 6.412-3.37 9.021-3.862a6.61 6.61 0 0 1-.171-1.547l.003-.115c.058-2.315 1.261-4.095 2.687-3.973 1.426.12 2.534 2.096 2.478 4.409a6.52 6.52 0 0 1-.146 1.243c2.58.505 5.352 1.787 8.914 3.844-.702-1.293-1.33-2.459-1.929-3.57-.943-.73-1.926-1.682-3.933-2.713 1.38.359 2.367.772 3.137 1.234C13.971 6.406 13.479 4.9 11.391 0z"
STEPS = ("M2 20.4 V11.5 A10 10 0 0 1 22 11.5 V20.4 L20.3 22.5 L17 19.6 L13.7 22.5 L10.3 22.5 L7 19.6 L3.7 22.5 Z", "M2 22.5 V11.5 A10 10 0 0 1 22 11.5 V22.5 L18.7 19.6 L15.3 22.5 L12 19.6 L8.7 22.5 L5.3 19.6 Z")
# what the theme has no icon for, by the names rEFInd looks for
SMALL = {"func_exit": "logout", "func_bootorder": "swap_horiz", "func_install": "download",
         "tool_memtest": "speed", "tool_part": "hard_drive", "tool_rescue": "help", "tool_windows_rescue": "help", "tool_fwupdate": "deployed_code_update", "tool_netboot": "lan"}


def svg(w, h, body): return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{body}</svg>'
def draw(out, w, h, body):
    out.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["rsvg-convert", "-o", str(out)], input=svg(w, h, body).encode(), check=True)


def logo(x, y, size, color): return f'<path transform="translate({x} {y}) scale({size / 22.79})" fill="{color}" d="{LOGO}"/>'
def rara(x, y, size, step=0, shut=False):
    eyes = "".join(f'<rect x="{e - 2.6}" y="{10.6 - (0.55 if shut else 3.2)}" width="5.2" height="{1.1 if shut else 6.4}" rx="{0.55 if shut else 2.6}" fill="{C["night"] if shut else "white"}"/>' + ("" if shut else f'<circle cx="{e + 0.9}" cy="10.6" r="1.35" fill="#101418"/>') for e in (7.9, 16.1))
    return f'<g transform="translate({x} {y}) scale({size / 24})"><path fill="{C["rose"]}" d="{STEPS[step]}"/>{eyes}<rect x="10.6" y="15.2" width="2.8" height="0.9" rx="0.45" fill="{C["night"]}" opacity="0.8"/></g>'
def cookie(x, y, r, color, lobes=4, deep=0.165, turn=45):
    """the soft shape with lobes of Material 3"""
    top = max((1 + deep * math.cos(lobes * math.radians(a - turn))) * abs(math.cos(math.radians(a))) for a in range(360))
    at = [(r / top * (1 + deep * math.cos(lobes * math.radians(a - turn))), math.radians(a)) for a in range(0, 360, 2)]
    return f'<path fill="{color}" d="M' + "L".join(f"{x + d * math.cos(a):.2f} {y + d * math.sin(a):.2f}" for d, a in at) + 'Z"/>'


def sign(x, y, r):
    """the logo in its shape, and the name below"""
    s = r * 1.06
    return cookie(x, y, r, C["shape"]) + logo(x - s / 2, y - s / 2 - r * 0.07, s, C["rose"]) + f'<text x="{x}" y="{y + r * 1.84}" font-family="Space Grotesk, sans-serif" font-weight="700" font-size="{r * 0.8}" text-anchor="middle" fill="{C["white"]}">Ararya</text>'


def refind(out, jobs):
    given = HERE / "assets/refind"; both = json.loads((HERE / "assets/icons/glyphs.json").read_text()); glyphs = both["line"] | both["fill"]
    # who is at home here, then Rara on her way to the pill
    mid = W / 2
    dots = "".join(f'<circle cx="{mid - 190 + i * 62}" cy="1290" r="{17 if i == 8 else 7}" fill="{C["rose"] if i == 8 else C["dim"]}"/>' for i in range(9))
    jobs.append((out / "background.png", W, H, f'<rect width="{W}" height="{H}" fill="{C["night"]}"/>' + sign(mid, 320, 130) + rara(mid - 396, 1205, 156) + dots))
    (out / "icons").mkdir(parents=True, exist_ok=True)
    for p in given.glob("*.png"): shutil.copyfile(p, out / "icons" / p.name)
    jobs.append((out / "icons/os_arch.png", 256, 256, logo(24, 20, 208, C["white"])))
    for n in ("os_win", "os_win8"): jobs.append((out / f"icons/{n}.png", 256, 256, "".join(f'<rect x="{x}" y="{y}" width="112" height="112" fill="{C["white"]}"/>' for x in (12, 132) for y in (12, 132))))
    for n, g in SMALL.items(): jobs.append((out / f"icons/{n}.png", 160, 160, f'<path transform="scale({160 / 960})" fill="{C["white"]}" d="{glyphs[g]}"/>'))
    jobs.append((out / "selection_big.png", 288, 288, cookie(144, 144, 143, C["shape"])))
    jobs.append((out / "selection_small.png", 128, 128, cookie(64, 64, 63, C["shape"], 7, 0.05, 270)))
    # 95 letters and one for what it does not know, all of the same width
    esc = {38: "&amp;", 60: "&lt;", 62: "&gt;"}
    jobs.append((out / "font.png", 96 * 18, 34, '<g font-family="JetBrainsMono Nerd Font Mono, JetBrains Mono, monospace" font-size="28" font-weight="500" text-anchor="middle" fill="black">' + "".join(f'<text x="{i * 18 + 9}" y="26">{esc.get(32 + i, chr(32 + i)) if i < 95 else "?"}</text>' for i in range(96)) + "</g>"))
    shutil.copyfile(given / "LICENSE", out / "LICENSE"); shutil.copyfile(given / "README", out / "README")
    (out / "theme.conf").write_text("""# Ararya Shell. Only looks: what is started, and after how long, stays in refind.conf
resolution max
banner themes/ararya/background.png
banner_scale fillscreen
icons_dir themes/ararya/icons
big_icon_size 160
small_icon_size 64
selection_big themes/ararya/selection_big.png
selection_small themes/ararya/selection_small.png
font themes/ararya/font.png
hideui hints,arrows,badges
""")


SCRIPT = r"""// Ararya Shell: Rara eats her way through the start of the computer
w = Window.GetWidth(); h = Window.GetHeight(); k = h / 1600;
fun pic(name) { i = Image(name); return i.Scale(Math.Int(i.GetWidth() * k), Math.Int(i.GetHeight() * k)); }

ground = Image("background.png"); big = w / ground.GetWidth(); if (h / ground.GetHeight() > big) big = h / ground.GetHeight();
ground = ground.Scale(Math.Int(ground.GetWidth() * big), Math.Int(ground.GetHeight() * big));
back = Sprite(ground); back.SetX((w - ground.GetWidth()) / 2); back.SetY((h - ground.GetHeight()) / 2); back.SetZ(-100);
mark = pic("logo.png"); sign = Sprite(mark); sign.SetX((w - mark.GetWidth()) / 2); sign.SetY(h * 0.39 - mark.GetHeight() / 2);

COUNT = 15; gap = 46 * k; row = h * 0.65; left = w / 2 - gap * (COUNT - 1) / 2;
dot = pic("dot.png"); pill = pic("pill.png");
for (i = 0; i < COUNT; i++) {
    img = dot; if (i == COUNT - 1) img = pill;
    dots[i].x = left + gap * i; dots[i].s = Sprite(img); dots[i].s.SetX(dots[i].x - img.GetWidth() / 2); dots[i].s.SetY(row - img.GetHeight() / 2);
}
walk[0] = pic("rara-0.png"); walk[1] = pic("rara-1.png"); blink = pic("rara-shut.png");
rara = Sprite(walk[0]); rara.SetZ(10); size = walk[0].GetWidth();

starting = Plymouth.GetMode() == "boot"; at = 0; goal = 0; tick = 0; asking = 0;
fun step() {
    tick++;
    if (!starting && goal < 1) goal += 0.006;      // on the way down nobody says how far it is
    if (goal > at) at += (goal - at) * 0.06;
    x = left - gap + (gap * COUNT) * at;
    img = walk[Math.Int(tick / 9) % 2]; if (tick % 190 > 182) img = blink;
    rara.SetImage(img); rara.SetX(x - size / 2); rara.SetY(row - size / 2 - Math.Abs(Math.Sin(tick * 0.09)) * 7 * k);
    for (i = 0; i < COUNT; i++) {
        o = 1; if (dots[i].x < x + size * 0.45) o = 0;
        if (asking) o = 0;
        dots[i].s.SetOpacity(o);
    }
    rara.SetOpacity(1 - asking);
}
Plymouth.SetRefreshFunction(step);
fun progress(time, part) { if (part > goal) goal = part; if (goal > 1) goal = 1; }
Plymouth.SetBootProgressFunction(progress);
fun quit() { goal = 1; }
Plymouth.SetQuitFunction(quit);

// what it asks (the password of a locked disk) and what it says
bead = pic("bead.png"); words = Sprite(); said = Sprite();
fun ask(prompt, n) {
    asking = 1; t = Image.Text(prompt, TEXT_R, TEXT_G, TEXT_B); words.SetImage(t); words.SetOpacity(1); words.SetX((w - t.GetWidth()) / 2); words.SetY(row - 60 * k);
    if (n > 24) n = 24;
    for (i = 0; i < 24; i++) { if (i < n) { beads[i] = Sprite(bead); beads[i].SetX(w / 2 - n * 16 * k + i * 32 * k); beads[i].SetY(row + 10 * k); } else beads[i] = NULL; }
}
Plymouth.SetDisplayPasswordFunction(ask);
fun normal() { asking = 0; words.SetOpacity(0); for (i = 0; i < 24; i++) beads[i] = NULL; }
Plymouth.SetDisplayNormalFunction(normal);
fun say(text) { t = Image.Text(text, TEXT_R, TEXT_G, TEXT_B); said.SetImage(t); said.SetOpacity(1); said.SetX((w - t.GetWidth()) / 2); said.SetY(h * 0.86); }
fun hush(text) { said.SetOpacity(0); }
Plymouth.SetMessageFunction(say); Plymouth.SetHideMessageFunction(hush);
"""


def plymouth(out, jobs):
    jobs.append((out / "background.png", 64, 40, f'<rect width="64" height="40" fill="{C["night"]}"/>'))
    jobs.append((out / "logo.png", 560, 500, sign(280, 160, 156)))
    for n, s, shut in (("rara-0", 0, False), ("rara-1", 1, False), ("rara-shut", 0, True)): jobs.append((out / f"{n}.png", 132, 132, rara(0, 0, 132, s, shut)))
    for n, s, col in (("dot", 14, C["dim"]), ("pill", 30, C["rose"]), ("bead", 18, C["rose"])): jobs.append((out / f"{n}.png", s, s, f'<circle cx="{s / 2}" cy="{s / 2}" r="{s / 2}" fill="{col}"/>'))
    out.mkdir(parents=True, exist_ok=True); t = SCRIPT
    for i, k in enumerate(("TEXT_R", "TEXT_G", "TEXT_B")): t = t.replace(k, f"{int(C['white'][1 + i * 2:3 + i * 2], 16) / 255:.3f}")
    (out / "ararya.script").write_text(t)
    (out / "ararya.plymouth").write_text("[Plymouth Theme]\nName=Ararya\nDescription=Rara eats her way through the start\nModuleName=script\n\n[script]\nImageDir=/usr/share/plymouth/themes/ararya\nScriptFile=/usr/share/plymouth/themes/ararya/ararya.script\n")


def make(folder):
    out = Path(folder); jobs = []; colors()
    refind(out / "refind", jobs); plymouth(out / "plymouth", jobs)
    with ThreadPoolExecutor(4) as pool: list(pool.map(lambda j: draw(*j), jobs))



# ---- putting it in place
SYS = Path(os.environ.get("ARARYA_ROOT_DIR") or "/")
HOOKS = re.compile(r"^(HOOKS=\()([^)\n]*)(\))", re.M)
SAVED = ".before-ararya"
def run(*a):
    if SYS != Path("/"): print("would run", *a); return
    subprocess.run(a, check=True)
def rights():
    if os.geteuid() != 0 and SYS == Path("/"): sys.exit("This needs an administrator")
def esp():
    for d in ("boot/EFI/refind", "efi/EFI/refind", "boot/efi/EFI/refind", "boot/EFI/BOOT"):
        if (SYS / d / "refind.conf").is_file(): return SYS / d
    sys.exit("rEFInd was not found. Nothing was changed")
def change(f, text):
    """keeps the file as it was, once, and writes the new one next to it before it takes its place"""
    old = f.with_name(f.name + SAVED)
    if text == f.read_text(): return
    if not old.exists(): shutil.copyfile(f, old)
    new = f.with_name(f.name + ".new")
    with new.open("w") as o: o.write(text); o.flush(); os.fsync(o.fileno())
    shutil.copymode(f, new); new.replace(f)
def place(source, target):
    new = target.with_name(target.name + ".new"); shutil.rmtree(new, ignore_errors=True); target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copytree(source, new, ignore=lambda d, names: [n for n in names if (Path(d) / n).is_symlink()], copy_function=shutil.copyfile)
    for p in [new, *new.rglob("*")]: p.chmod(0o755 if p.is_dir() else 0o644)
    shutil.rmtree(target, ignore_errors=True); new.rename(target)
def hooks_file():
    """the file whose list of hooks counts: what is in mkinitcpio.conf.d is read after mkinitcpio.conf"""
    out = [f for f in [SYS / "etc/mkinitcpio.conf", *sorted((SYS / "etc/mkinitcpio.conf.d").glob("*.conf"))] if f.is_file() and HOOKS.search(f.read_text(errors="replace"))]
    return out[-1] if out else None
def files(r): return [r / "refind.conf", r.parents[1] / "refind_linux.conf", SYS / "etc/mkinitcpio.conf", *[SYS / "etc/mkinitcpio.conf.d" / p.name.removesuffix(SAVED) for p in (SYS / "etc/mkinitcpio.conf.d").glob("*" + SAVED)]]


def splash(r):
    """asks the kernel for the animation, only in the entry that comes first. Says whether it could"""
    did = False; f = r.parents[1] / "refind_linux.conf"          # for kernels rEFInd finds by itself
    if f.is_file():
        lines = f.read_text().splitlines(keepends=True)
        for i, l in enumerate(lines):
            if m := re.match(r'(\s*(?:"[^"]*"|[^\s"#]+)\s+")([^"]*)(".*)', l, re.S):
                if "splash" not in m[2].split(): lines[i] = m[1] + (m[2] + " splash").strip() + m[3]
                change(f, "".join(lines)); did = True; break
    f = r / "refind.conf"; text = f.read_text()                  # for those written down there
    for m in re.finditer(r'^([ \t]*options[ \t]+")([^"\n]*root=[^"\n]*)(")', text, re.M):
        if "splash" not in m[2].split(): change(f, text[:m.start()] + m[1] + m[2] + " splash" + m[3] + text[m.end():])
        did = True; break
    return did
def icons(text, have):
    """entries that name their own picture get the new one of the same name"""
    return re.sub(r"^([ \t]*icon[ \t]+\S*?/?)icons/([\w-]+\.png)", lambda m: m[1] + "themes/ararya/icons/" + m[2] if m[2] in have and "themes/" not in m[1] else m[0], text, flags=re.M)


def put(folder):
    rights(); r = esp()
    for n in ("refind/theme.conf", "plymouth/ararya.script"):
        if not (folder / n).is_file(): sys.exit("The themes are not drawn yet")
    if not (SYS / "usr/bin/plymouth-set-default-theme").exists(): sys.exit("Plymouth is not installed")
    conf = hooks_file(); text = conf.read_text() if conf else ""; m = HOOKS.search(text)
    hooks = m[2].split() if m else []
    first = next((h for h in ("systemd", "udev") if h in hooks), None)
    if not first: sys.exit("The list of hooks for mkinitcpio is not one this knows. Nothing was changed")
    place(folder / "refind", r / "themes/ararya"); place(folder / "plymouth", SYS / "usr/share/plymouth/themes/ararya")
    menu = icons((r / "refind.conf").read_text(), {p.name for p in (folder / "refind/icons").glob("*.png")}); line = "include themes/ararya/theme.conf"
    try:
        if line not in menu.splitlines(): menu = menu.rstrip("\n") + "\n\n# The looks of Ararya Shell. Remove this line for the old ones\n" + line + "\n"
        change(r / "refind.conf", menu)
        if "plymouth" not in hooks: hooks.insert(hooks.index(first) + 1, "plymouth"); change(conf, text[:m.start()] + m[1] + " ".join(hooks) + m[3] + text[m.end():])
        run("plymouth-set-default-theme", "ararya")
        kernels = [p.stem for p in sorted((SYS / "etc/mkinitcpio.d").glob("*.preset"))]
        # with two kernels, the other one keeps starting the way it always did until its next update
        now = os.uname().release; mine = next((k for k in sorted(kernels, key=len, reverse=True) if k != "linux" and now.endswith(k.removeprefix("linux"))), "linux")
        run("mkinitcpio", "-p", mine if mine in kernels else kernels[0])
        if not splash(r): print("The menu has its new looks. The animation needs the word splash in the options of the kernel; they were not found")
    except (OSError, subprocess.CalledProcessError, IndexError):
        undo(); raise


def undo():
    rights(); r = esp(); hooks = False
    for f in files(r):
        old = f.with_name(f.name + SAVED)
        if old.is_file(): shutil.copyfile(old, f); old.unlink(); hooks |= "etc" in f.parts
    shutil.rmtree(r / "themes/ararya", ignore_errors=True)
    if hooks: run("mkinitcpio", "-P")


try:
    if len(sys.argv) == 3 and sys.argv[1] == "make": make(sys.argv[2])
    elif len(sys.argv) == 3 and sys.argv[1] == "put": put(Path(sys.argv[2]))
    elif sys.argv[1:] == ["undo"]: undo()
    else: sys.exit(__doc__)
except (OSError, subprocess.CalledProcessError) as e: sys.exit(f"{type(e).__name__}: {e}")
