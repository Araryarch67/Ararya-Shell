"""The ways to open something: Wine, Proton, Android, Darling. What each one needs, and which are on."""
import contextlib, fcntl, json, os, re, shutil, subprocess
from pathlib import Path
import game
from . import listing, wine
from .base import ARCH, lacking, missing, ROOT

WAYS = {"wine": "Windows programs", "proton": "Windows games", "android": "Android apps", "mac": "macOS apps"}
ON = ROOT / "on.json"

def turned():
    try: return [w for w in json.loads(game.read(ON) or "[]") if w in WAYS]
    except ValueError: return []

def turn(way, on):
    ROOT.mkdir(parents=True, exist_ok=True)
    with open(ROOT / ".lock", "w") as l: fcntl.flock(l, fcntl.LOCK_EX); game.write(ON, json.dumps([w for w in WAYS if (on if w == way else w in turned())]))

def on(way): return way in turned() and not lacking(way)

def cards():
    """the driver each graphics card runs on. A card is never moved to another driver from here"""
    out = []
    for d in Path("/sys/bus/pci/devices").glob("*"):
        with contextlib.suppress(OSError):
            if (d / "class").read_text().startswith("0x03"): out.append((d / "driver").resolve(strict=True).name)
    return out

def extras(way):
    """Vulkan, which draws DirectX. Programs that open small 32-bit games in Proton need it twice"""
    drivers = {"nvidia": "nvidia-utils", "nouveau": "vulkan-nouveau", "i915": "vulkan-intel", "xe": "vulkan-intel", "amdgpu": "vulkan-radeon", "radeon": "vulkan-radeon"}
    p = ["vulkan-icd-loader", *dict.fromkeys(drivers[c] for c in cards() if c in drivers)]
    return [*p, "vulkan-tools", "winetricks"] if way == "wine" else [*p, *("lib32-" + x for x in p), "vulkan-tools"] if way == "proton" else []

def vulkan():
    """a real graphics card with Vulkan 1.3, which DXVK needs"""
    try: t = subprocess.run(["vulkaninfo", "--summary"], capture_output=True, text=True, errors="replace", timeout=25).stdout
    except (OSError, subprocess.SubprocessError): return False
    for b in re.split(r"(?m)^GPU\d+:", t)[1:]:
        v = re.search(r"apiVersion\s*=\s*(\d+)\.(\d+)", b)
        if v and (int(v[1]), int(v[2])) >= (1, 3) and "TYPE_CPU" not in b: return True
    return False

def direct(): t = game.read(wine.room("wine") / "user.reg"); return all(re.search(rf'"\*?{d}"="native', t) for d in ("d3d11", "d3d12"))

def weigh(packs):
    """what pacman would fetch, with everything they pull in"""
    try: r = subprocess.run(["pacman", "-S", "--needed", "-p", "--print-format", "%s", *packs], capture_output=True, text=True, timeout=20)
    except (OSError, subprocess.SubprocessError): return 0
    return 0 if r.returncode else sum(int(x) for x in r.stdout.split() if x.isdigit())

def helper(): return next((h for h in ("yay", "paru") if shutil.which(h)), "")

def ways():
    out = {}; have = listing.phones()
    for w, name in WAYS.items():
        need = lacking(w); packs = list(dict.fromkeys(need + missing(extras(w)))); is_on = w in turned() and not need; gets = []; trouble = ""
        if not is_on:
            if packs and w != "mac":
                n = weigh(packs); gets.append(dict(what=", ".join(packs), source="the packages of Arch" if ARCH else "your distribution", size=n))
                if ARCH and w == "proton" and not n and not re.search(r"(?m)^\[multilib\]", game.read(Path(os.environ.get("ARARYA_PACMAN_CONF", "/etc/pacman.conf")))): trouble = "multilib"
            if w == "wine" and not direct(): gets.append(dict(what="DXVK and VKD3D-Proton: DirectX 8 to 12, drawn by your graphics card through Vulkan", source="GitHub", size=24_500_000))
            if w == "proton" and not (wine.room(w) / "user.reg").exists():
                own = any(t["own"] for t in game.installed()); gets.append(dict(what="The Linux runtime of Steam" if own else "Proton, with DXVK and VKD3D-Proton in it, and the Linux runtime of Steam", source="Valve" if own else "GitHub and Valve", size=195_000_000 if own else 700_000_000))
            if w == "mac" and need: gets.append(dict(what="Darling (darling-bin)", source="the AUR", size=118_000_000)); trouble = "" if helper() else "helper" if ARCH else "arch"
            if w == "android" and not have and not os.access("/dev/kvm", os.W_OK): trouble = "kvm"
        out[w] = dict(on=is_on, name=name, gets=gets, needs=packs, trouble=trouble, phones=len(have) if w == "android" else 0)
    return out
