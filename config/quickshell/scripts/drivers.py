#!/usr/bin/env python3
"""Drivers of this computer for Ararya Shell Settings.
  drivers.py list    every graphics card first, then network, sound and the rest, as JSON
  drivers.py test    really tries them, one JSON line per check
  drivers.py fix     in a terminal: installs what is missing; pacman shows the list and asks first"""
import json, os, re, shutil, struct, subprocess, sys, time
from pathlib import Path

PCI, USB = Path("/sys/bus/pci/devices"), Path("/sys/bus/usb/devices")
MAKER = {"10de": "nvidia", "8086": "intel", "1002": "amd"}
REL = os.uname().release


def run(*a, t=15, **k):
    try: r = subprocess.run(a, capture_output=True, text=True, errors="replace", timeout=t, stdin=subprocess.DEVNULL, **k); return r.returncode, r.stdout + r.stderr
    except FileNotFoundError: return 127, ""
    except subprocess.TimeoutExpired: return 124, ""
def read(p):
    try: return Path(p).read_text(errors="replace").strip()
    except OSError: return ""
def link(p): return os.path.basename(os.path.realpath(p)) if os.path.exists(p) else ""

_have = None
def modules(): return any(os.path.isdir(f"{d}/{REL}") for d in ("/usr/lib/modules", "/lib/modules", "/run/booted-system/kernel-modules/lib/modules"))
def have(p=None):
    global _have
    if _have is None: _have = dict(l.split(" ", 1) for l in run("pacman", "-Q")[1].splitlines() if " " in l)
    return _have if p is None else _have.get(p, "")
def kernels(): return [k for k in ("linux", "linux-lts", "linux-zen", "linux-hardened", "linux-cachyos") if have(k)]


def cards():
    out = []
    names = {}
    for block in run("lspci", "-D", "-mm", "-nn", "-k")[1].splitlines():
        m = re.match(r'(\S+) "([^"]*)" "([^"]*)" "([^"]*)"', block)
        if m: names[m[1]] = m[4]
    for d in sorted(PCI.iterdir()):
        cls = read(d / "class")
        if not cls.startswith("0x03"): continue
        dev = read(d / "device")[2:]
        name = re.sub(r"\s*\[[0-9a-f]{4}\]$", "", names.get(d.name, dev)); short = re.search(r"\[([^\[\]]+)\]", name)
        out.append({"pci": d.name, "maker": MAKER.get(read(d / "vendor")[2:], "other"), "dev": int(dev, 16), "name": short[1] if short else name, "driver": link(d / "driver"), "main": read(d / "boot_vga") == "1",
            "power": read(d / "power/runtime_status"), "node": next((str(x) for x in (Path("/dev/dri") / n.name for n in (d / "drm").glob("renderD*")) if x.exists()), "") if (d / "drm").exists() else ""})
    return out


def wants(c):
    """Packages a card needs: (name, what for, needed for games)."""
    p = []
    if c["maker"] == "nvidia":
        if c["dev"] < 0x1E00:     # older than Turing: the driver in the repositories dropped them
            p += [("vulkan-nouveau", "Vulkan, the open driver"), ("lib32-vulkan-nouveau", "Vulkan for 32-bit games")]
        else:
            other = [k for k in kernels() if k not in ("linux", "linux-lts")]
            if have("nvidia-open-dkms") or have("nvidia-dkms") or other:
                p += [(next((n for n in ("nvidia-dkms", "nvidia-open-dkms") if have(n)), "nvidia-open-dkms"), "Kernel driver")] + [(k + "-headers", "To build the driver for " + k) for k in kernels()]
            else: p += [({"linux": "nvidia-open", "linux-lts": "nvidia-open-lts"}[k], "Kernel driver for " + k) for k in kernels()]
            p += [("nvidia-utils", "Vulkan and OpenGL"), ("lib32-nvidia-utils", "The same for 32-bit games"), ("libva-nvidia-driver", "Video decoding"), ("nvidia-settings", "Settings window")]
            if len(cards()) > 1: p.append(("nvidia-prime", "Runs a game on this card"))
    elif c["maker"] == "intel": p += [("mesa", "OpenGL"), ("lib32-mesa", "OpenGL for 32-bit games"), ("vulkan-intel", "Vulkan"), ("lib32-vulkan-intel", "Vulkan for 32-bit games"), ("intel-media-driver", "Video decoding")]
    elif c["maker"] == "amd": p += [("mesa", "OpenGL and video decoding"), ("lib32-mesa", "OpenGL for 32-bit games"), ("vulkan-radeon", "Vulkan"), ("lib32-vulkan-radeon", "Vulkan for 32-bit games")]
    else: p += [("mesa", "OpenGL")]
    return p
COMMON = [("vulkan-icd-loader", "Finds the Vulkan drivers"), ("lib32-vulkan-icd-loader", "The same for 32-bit games"), ("vulkan-tools", "Tests Vulkan"), ("mesa-utils", "Tests OpenGL"), ("libva-utils", "Tests video decoding"), ("linux-firmware", "Firmware for most devices")]


def here(p):
    """without what this distribution does not have under any name"""
    if ARCH: return p
    can = set(run("pacman", "-T", "--offered", *(n for n, _ in p), t=90)[1].split()); return [(n, w) for n, w in p if have(n) or n in can]
def rows(p): return [{"name": n, "note": w, "version": have(n)} for n, w in here(p)]
def modver(m): return read(f"/sys/module/{m}/version") or (run("modinfo", "-F", "version", m)[1].strip().split("\n")[0] if m else "") or "Linux " + REL.split("-")[0]


def others():
    out = []
    text = run("lspci", "-D", "-mm", "-k")[1]
    for l in text.splitlines():
        m = re.match(r'(\S+) "([^"]*)" "([^"]*)" "([^"]*)"', l)
        if not m: continue
        d = PCI / m[1]; cls = read(d / "class")[2:6]
        kind = {"0280": ("Wi-Fi", "wifi"), "0200": ("Ethernet", "lan"), "0403": ("Sound", "volume_up"), "0401": ("Sound", "volume_up"), "0108": ("Disk", "hard_drive"), "0106": ("Disk", "hard_drive"), "0c03": ("USB", "usb")}.get(cls)
        if kind: out.append({"kind": kind[0], "icon": kind[1], "name": m[4], "maker": m[3].replace(" Corporation", ""), "driver": link(d / "driver")})
    for d in USB.iterdir() if USB.exists() else []:
        for i in d.glob("*:1.0"):
            c = read(i / "bInterfaceClass"); kind = {"e0": ("Bluetooth", "bluetooth"), "0e": ("Camera", "photo_camera")}.get(c)
            if kind: out.append({"kind": kind[0], "icon": kind[1], "name": read(d / "product") or read(d / "idVendor") + ":" + read(d / "idProduct"), "maker": read(d / "manufacturer"), "driver": link(i / "driver")})
    order = ["Wi-Fi", "Bluetooth", "Ethernet", "Sound", "Camera", "Disk", "USB"]
    out.sort(key=lambda o: order.index(o["kind"]))
    seen, keep = set(), []
    for o in out:
        k = (o["kind"], o["name"], o["driver"])
        if k not in seen: seen.add(k); keep.append(o)
    return keep


def listing():
    cs = cards()
    for c in cs: c["packages"] = rows(wants(c)); c["version"] = modver(c["driver"]) if c["driver"] else ""
    extra = list(COMMON)
    if read("/proc/cpuinfo").find("GenuineIntel") > 0: extra.append(("intel-ucode", "Fixes for the processor"))
    elif read("/proc/cpuinfo").find("AuthenticAMD") > 0: extra.append(("amd-ucode", "Fixes for the processor"))
    if any(o["kind"] == "Sound" and "Intel" in o["maker"] for o in others()): extra.append(("sof-firmware", "Sound on newer laptops"))
    return {"cards": cs, "common": rows(extra), "others": others(), "kernel": REL, "multilib": multilib()}
# 32-bit packages and the lists below are those of Arch. Elsewhere only what the distribution has is asked for
ARCH = os.path.exists("/etc/pacman.conf")
def multilib(): return not ARCH or bool(re.search(r"^\[multilib\]", read("/etc/pacman.conf"), re.M))
def missing():
    l = listing(); return list(dict.fromkeys(p["name"] for g in [c["packages"] for c in l["cards"]] + [l["common"]] for p in g if not p["version"]))


def test():
    n = [0, 0, 0]
    def say(group, name, ok, note="", fix=""):       # ok: True, False, or None for "good to know"
        n[0 if ok else 2 if ok is None else 1] += 1
        print(json.dumps({"group": group, "name": name, "ok": ok, "note": note, "fix": fix}), flush=True)
    cs = cards()
    G = "System"
    say(G, "Kernel and its modules", modules(), REL if modules() else "The kernel was updated, the new one starts after a restart", "restart")
    miss = missing()
    say(G, "Driver packages", not miss, "Nothing is missing" if not miss else "Missing: " + ", ".join(miss), "packages" if miss else "")
    code, vk = run("vulkaninfo", "--summary", t=25)
    devices = [dict(re.findall(r"^\s*(\w+)\s*=\s*(.+?)\s*$", b, re.M)) for b in re.split(r"^GPU\d+:$", vk, flags=re.M)[1:]]
    for c in cs:
        G = c["name"]
        good = {"nvidia": ("nvidia", "nouveau"), "intel": ("i915", "xe"), "amd": ("amdgpu", "radeon")}.get(c["maker"])
        if c["driver"] == "vfio-pci": say(G, "Kernel driver", None, "Set aside for a virtual machine by Ararya Emulator"); continue
        say(G, "Kernel driver", bool(c["driver"]) and (not good or c["driver"] in good), c["driver"] + " " + modver(c["driver"]) if c["driver"] else "No driver is running this card", "" if c["driver"] else "packages")
        if c["driver"] == "nvidia":
            m = re.search(r"\b(\d+\.\d+(?:\.\d+)?)\b", read("/proc/driver/nvidia/version")); k = m[1] if m else ""; u = have("nvidia-utils").split("-")[0]
            say(G, "Driver parts fit together", bool(k) and k == u, f"{k} in the kernel, {u or 'none'} for programs" + ("" if k == u else ". Restart after an update"), "" if k == u else "restart")
            say(G, "Screens through this card", read("/sys/module/nvidia_drm/parameters/modeset") == "Y", "nvidia_drm.modeset is on" if read("/sys/module/nvidia_drm/parameters/modeset") == "Y" else "Add nvidia_drm.modeset=1 to the kernel options")
            code, t = run("nvidia-smi", "--query-gpu=pci.bus_id,temperature.gpu,power.draw,memory.total", "--format=csv,noheader")
            row = next((r.split(", ") for r in t.splitlines() if r.lower().endswith("mib") and r.split(",")[0].lower().endswith(c["pci"][-7:])), None)
            say(G, "Answers questions", code == 0 and bool(row), f"{row[1]}°C, {row[2]}, {row[3]} of memory" if row else "nvidia-smi gives no answer")
        vid = {"nvidia": "0x10de", "intel": "0x8086", "amd": "0x1002"}.get(c["maker"])
        mine = [i for i, d in enumerate(devices) if d.get("vendorID", "").lower() == vid and int(d.get("deviceID", "0"), 16) == c["dev"]]
        d = devices[mine[0]] if mine else None
        say(G, "Vulkan", bool(d), f"{d.get('apiVersion', '').split(' ')[0]}, {d.get('driverInfo', d.get('driverName', ''))}" if d else "Games through Proton need it", "" if d else "packages")
        env = os.environ | ({"__NV_PRIME_RENDER_OFFLOAD": "1", "__GLX_VENDOR_LIBRARY_NAME": "nvidia", "__VK_LAYER_NV_optimus": "NVIDIA_only"} if c["driver"] == "nvidia" else {"DRI_PRIME": "pci-" + re.sub(r"[:.]", "_", c["pci"])} if not c["main"] else {})
        code, gl = run("glxinfo", "-B", env=env)
        r = re.search(r"OpenGL renderer string: (.+)", gl); v = re.search(r"OpenGL core profile version string: (\S+)", gl)
        soft = bool(r) and "llvmpipe" in r[1]
        right = bool(r) and not soft and (c["driver"] != "nvidia" or "NVIDIA" in r[1])
        say(G, "OpenGL", right, (r[1].split("/")[0].strip() + ", " + (v[1] if v else "")) if right else "Runs on the processor, very slow" if soft else "No answer", "" if right else "packages")
        if d and shutil.which("vkcube"):
            t0 = time.time(); code, o = run("vkcube", "--c", "240", "--gpu_number", str(mine[0]), "--present_mode", "0", "--width", "480", "--height", "480", t=20, env=env)
            took = time.time() - t0; okay = code == 0 and not re.search(r"(?i)error|failed|assert", o)
            say(G, "Draws a 3D scene", okay, f"240 pictures in {took:.1f} s" if okay else "The test picture did not come up")
        if c["node"]:
            env2 = os.environ | {"LIBVA_DRIVER_NAME": "nvidia"} if c["driver"] == "nvidia" else {k: v for k, v in os.environ.items() if k != "LIBVA_DRIVER_NAME"}
            code, va = run("vainfo", "--display", "drm", "--device", c["node"], env=env2)
            codecs = [n for n, k in (("H.264", "H264"), ("HEVC", "HEVC"), ("VP9", "VP9"), ("AV1", "AV1")) if re.search(rf"VAProfile{k}\w*\s*:\s*VAEntrypointVLD", va)]
            say(G, "Plays video on the card", True if codecs else None, ", ".join(codecs) or "Videos play on the processor")
        if c["driver"] == "nvidia" and not c["main"]: say(G, "Sleeps when nobody needs it", None, {"active": "Awake right now", "suspended": "Asleep, saves battery"}.get(c["power"], c["power"] or "Unknown"))
    G = "Games"
    if ARCH: say(G, "32-bit packages (multilib)", multilib(), "On" if multilib() else "Steam needs them. Turn on [multilib] in /etc/pacman.conf", "" if multilib() else "multilib")
    libs = []
    for c in cs:
        f = {"nvidia": "libGLX_nvidia.so.0", "i915": "libvulkan_intel.so", "xe": "libvulkan_intel.so", "amdgpu": "libvulkan_radeon.so"}.get(c["driver"])
        if not f: continue
        p = Path("/usr/lib32") / f; ok = p.exists() and p.read_bytes()[:5] == b"\x7fELF\x01"
        if ok and c["driver"] == "nvidia": ok = os.path.realpath(p).endswith(have("nvidia-utils").split("-")[0])
        libs.append((c["name"], ok))
    if ARCH: say(G, "Vulkan for 32-bit games", bool(libs) and all(o for _, o in libs), "Fits the main driver" if libs and all(o for _, o in libs) else "Missing for " + ", ".join(a for a, o in libs if not o), "" if libs and all(o for _, o in libs) else "packages")
    mm = int(read("/proc/sys/vm/max_map_count") or 0); say(G, "Memory maps for big games", mm >= 1048576, f"{mm}" + ("" if mm >= 1048576 else ", some games need 1048576"), "" if mm >= 1048576 else "maps")
    say(G, "Fast Windows locks (NTSYNC)", True if os.path.exists("/dev/ntsync") else None, "Ready for Proton" if os.path.exists("/dev/ntsync") else "Not loaded, Proton uses the older way")
    st = run("steam-runtime-check-requirements")[0] if shutil.which("steam-runtime-check-requirements") else -1
    steam = bool(have("steam")); say(G, "Steam", True if steam else None, have("steam") or "Not installed, see Gaming")
    if shutil.which("gamemoded"):
        code, o = run("gamemoded", "-s"); say(G, "GameMode", code == 0, "Ready" if code == 0 else o.strip()[:120] or "Does not answer")
    else: say(G, "GameMode", None, "Not installed, see Gaming")
    G = "Other devices"
    for o in others():
        if o["kind"] in ("USB", "Disk"): continue
        say(G, o["kind"], bool(o["driver"]), o["name"] + ", " + (o["driver"] or "no driver"))
    code, log = run("journalctl", "-k", "-b", "--no-pager", "-o", "cat", t=20)
    bad = sorted({m[1] for m in re.finditer(r"(?i)direct firmware load for (\S+) failed", log)})
    if bad and not have("linux-firmware"): say(G, "Firmware", False, "Missing: " + ", ".join(bad[:3]), "packages")
    else: say(G, "Firmware", True if not bad else None, "Everything was found" if not bad else "Optional files not found: " + ", ".join(bad[:3]))
    print(json.dumps({"done": True, "good": n[0], "bad": n[1], "known": n[2]}), flush=True)


def fix():
    m = missing()
    if not multilib():
        print("Steam and 32-bit games need the multilib repository, which is off.")
        if input("Turn it on? This changes /etc/pacman.conf and updates the system. [y/N] ").lower() != "y": m = [p for p in m if not p.startswith("lib32-")]
        elif subprocess.run(["sudo", "sed", "-i.before-ararya", r"/^#\[multilib\]$/,/^#Include/s/^#//", "/etc/pacman.conf"]).returncode or subprocess.run(["sudo", "pacman", "-Syu"]).returncode: return print("That did not work, nothing else was changed.")
    if int(read("/proc/sys/vm/max_map_count") or 0) < 1048576:
        print("Some big games need more memory maps."); subprocess.run(["sudo", "sh", "-c", "echo 'vm.max_map_count = 1048576' > /etc/sysctl.d/80-ararya-games.conf && sysctl -q --system"])
    if not m: return print("No package is missing.")
    print("Installing:", " ".join(m), "\n")
    if subprocess.run(["sudo", "pacman", "-S", "--needed", *m]).returncode: print("\nNot finished. If a download was not found, update first with: sudo pacman -Syu")
    else: print("\nDone. Restart the computer when a kernel driver was installed.")


if __name__ == "__main__":
    a = sys.argv[1:] or [""]
    if a[0] == "list": print(json.dumps(listing()))
    elif a[0] == "test": test()
    elif a[0] == "fix":
        try: fix()
        except (KeyboardInterrupt, EOFError): print()
        input("\nPress Enter to close ")
    else: sys.exit(__doc__)
