"""Virtual machines for Ararya Emulator, on plain QEMU.
  emu.py list | create JSON | set NAME JSON | start NAME | stop NAME | kill NAME | eject NAME | trash NAME
Every machine is a folder in ~/VMs: machine.json, disk.img, vars.fd (firmware settings), tpm/.
"""
import contextlib, json, os, re, resource, shutil, signal, socket, subprocess, sys, time
from pathlib import Path

HOME = Path.home()
ROOT = Path(os.environ.get("ARARYA_VMS") or HOME / "VMs")
RUN = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}") / "ararya-vm"
FW = Path("/usr/share/edk2/x64")
SYS = Path("/sys/bus/pci/devices")
GB = 1 << 30


class Stop(Exception): pass
def text(p, d=""):
    try: return Path(p).read_text().strip()
    except OSError: return d


def ram(): return int(re.search(r"MemTotal:\s+(\d+)", text("/proc/meminfo"))[1]) * 1024
def free(): return int(re.search(r"MemAvailable:\s+(\d+)", text("/proc/meminfo"))[1]) * 1024


# ---- the graphics card
def pci_name(at):
    with contextlib.suppress(OSError, subprocess.SubprocessError):
        out = subprocess.run(["lspci", "-s", at, "-mm"], capture_output=True, text=True, timeout=5).stdout
        part = re.findall(r'"([^"]*)"', out)
        inner = re.search(r"\[(.+?)\]", part[2]) if len(part) > 2 else None
        if len(part) > 2:
            maker, model = part[1].split()[0].replace("Advanced", "AMD"), inner[1] if inner else part[2]
            return model if model.startswith(maker) else f"{maker} {model}"
    return at


def card():
    """The card a machine can get: one that does not drive the built-in screen, alone in its group."""
    out = dict(at="", name="", parts=[], group="", state="none", why="", user=False, planned=Path("/etc/udev/rules.d/05-ararya-vfio.rules").exists(), monitor=False)
    cards = [d for d in sorted(SYS.glob("*")) if text(d / "class").startswith("0x03")]
    def busy(d):
        for c in (d / "drm").glob("card*/card*-*"):
            if text(c / "status") == "connected" and re.search(r"eDP|LVDS|DSI", c.name): return True
        return False
    if len(cards) < 2:
        return out | dict(why="This computer has one graphics card, and Linux needs it itself.")
    main = next((d for d in cards if busy(d)), None) or next((d for d in cards if text(d / "boot_vga") == "1"), cards[0])
    rest = [d for d in cards if d != main]
    d = next((x for x in rest if text(x / "vendor") in ("0x10de", "0x1002")), rest[0])
    out.update(at=d.name, name=pci_name(d.name), other=pci_name(main.name))
    if not (d / "iommu_group").exists():
        return out | dict(state="off", why="IOMMU is off. Turn on VT-d or AMD-Vi in the BIOS, then come back.")
    group = (d / "iommu_group").resolve()
    out["group"] = group.name
    parts = [p for p in sorted((group / "devices").iterdir()) if not text(p / "class").startswith("0x0604")]
    out["parts"] = [p.name for p in parts]
    if any(p.name[:-1] != d.name[:-1] for p in parts):
        return out | dict(state="off", why="The card shares its group with other hardware, so it can not be given away safely.")
    drivers = {(p / "driver").resolve().name if (p / "driver").exists() else "" for p in parts}
    out["monitor"] = any(text(c / "status") == "connected" for c in (d / "drm").glob("card*/card*-*"))
    node = Path("/dev/vfio") / group.name
    out["user"] = os.access(node, os.R_OK | os.W_OK)
    out["state"] = "ready" if drivers == {"vfio-pci"} else "linux"
    if out["state"] == "ready" and not out["user"]: out["why"] = "The card is set aside for another user."
    return out


# ---- talking to a machine that runs
def alive(name):
    try: pid = int(text(RUN / name / "pid", "0"))
    except ValueError: return 0
    if not pid: return 0
    with contextlib.suppress(OSError):
        if f"guest={name},".encode() in Path(f"/proc/{pid}/cmdline").read_bytes(): return pid
    return 0


def ask(name, *commands):
    with socket.socket(socket.AF_UNIX) as s:
        s.settimeout(3); s.connect(str(RUN / name / "qmp")); f = s.makefile("rw")
        f.readline(); out = None
        for c in ({"execute": "qmp_capabilities"}, *commands):
            f.write(json.dumps(c) + "\n"); f.flush()
            while True:
                m = json.loads(f.readline())
                if "error" in m: raise Stop(m["error"]["desc"])
                if "return" in m: out = m["return"]; break
        return out


def read(name):
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9 ._-]{0,31}", name): raise Stop("Use letters, numbers and spaces for the name")
    f = ROOT / name / "machine.json"
    if not f.exists(): raise Stop("There is no machine with that name")
    return json.loads(f.read_text())


def write(name, m):
    f = ROOT / name / "machine.json"
    t = f.with_suffix(".new"); t.write_text(json.dumps(m, indent=1)); t.replace(f)


def iso_kind(p):
    try:
        with open(p, "rb") as f: f.seek(0x8028); label = f.read(32).decode("ascii", "replace").strip()
    except OSError: return "", ""
    n = (label + " " + p.name).lower()
    if re.search(r"virtio", n): return "drivers", label
    if re.search(r"win(dows)?[ _-]?10|19041|19045", n): return "windows10", label
    if re.search(r"win(dows)?[ _-]?11|ccco?ma_|cccoma", n): return "windows11", label
    return "linux", label


def isos():
    places, seen = [HOME / "Downloads", HOME, HOME / "ISO", HOME / "Documents", ROOT], {}
    with contextlib.suppress(OSError, subprocess.SubprocessError):
        places.insert(0, Path(subprocess.run(["xdg-user-dir", "DOWNLOAD"], capture_output=True, text=True, timeout=3).stdout.strip() or HOME))
    for d in places:
        with contextlib.suppress(OSError):
            for f in d.iterdir():
                if f.suffix.lower() == ".iso" and f.is_file() and f.resolve() not in seen:
                    kind, label = iso_kind(f)
                    seen[f.resolve()] = dict(path=str(f), name=f.name, size=f.stat().st_size, kind=kind, time=f.stat().st_mtime)
    return sorted(seen.values(), key=lambda i: -i["time"])


def listing():
    out = []
    for f in sorted(ROOT.glob("*/machine.json")):
        name = f.parent.name
        with contextlib.suppress(Stop, OSError, ValueError):
            m = read(name); disk = f.parent / "disk.img"
            out.append(m | dict(name=name, on=bool(alive(name)), used=disk.stat().st_blocks * 512 if disk.exists() else 0))
    need = [p for p in ("qemu-system-x86_64", "swtpm") if not shutil.which(p)] + ([] if (FW / "OVMF_CODE.4m.fd").exists() else ["edk2-ovmf"])
    at = ROOT if ROOT.exists() else HOME
    return dict(machines=out, isos=isos(), card=card(), missing=need, kvm=os.access("/dev/kvm", os.R_OK | os.W_OK),
        ram=ram(), free=free(), cpus=os.cpu_count(), room=shutil.disk_usage(at).free, limit=resource.getrlimit(resource.RLIMIT_MEMLOCK)[0])


def clean(m):
    top = ram() // GB
    kind = m.get("kind", "linux")
    if kind not in ("windows11", "windows10", "linux"): raise Stop("Unknown kind of system")
    iso = m.get("iso") or ""
    if iso and not Path(iso).is_file(): raise Stop("That ISO file is not there any more")
    return dict(kind=kind, ram=max(1, min(top - 2, int(m.get("ram", 4)))), cpus=max(1, min(os.cpu_count(), int(m.get("cpus", 2)))),
        gpu=bool(m.get("gpu")), games=bool(m.get("games")), full=bool(m.get("full")), iso=iso, disk=max(8, min(4000, int(m.get("disk", 64)))), fresh=bool(m.get("fresh", True)))


def create(name, m):
    m = clean(m)
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9 ._-]{0,31}", name): raise Stop("Use letters, numbers and spaces for the name")
    at = ROOT / name
    if at.exists(): raise Stop("There is already a machine with that name")
    if not m["iso"]: raise Stop("Choose an ISO file first")
    ROOT.mkdir(parents=True, exist_ok=True)
    at.mkdir()
    try:
        subprocess.run(["chattr", "+C", str(at)], capture_output=True)       # btrfs: no copy-on-write for disk images
        with open(at / "disk.img", "wb") as f: f.truncate(m["disk"] * GB)      # takes room only as it fills up
        shutil.copyfile(FW / "OVMF_VARS.4m.fd", at / "vars.fd")
        write(name, m)
    except OSError as e:
        shutil.rmtree(at); raise Stop(f"Could not make the disk: {e}")


def command(name, m, run, c=None):
    """The QEMU call for a machine, as a list."""
    at, win = ROOT / name, m["kind"].startswith("windows")
    c = c or {}
    q = lambda p: str(p).replace(",", ",,")
    cores = max(1, m["cpus"] // 2)
    smp = f"{cores * 2},sockets=1,cores={cores},threads=2" if m["cpus"] > 1 else "1"
    cpu = "host,migratable=off"
    if win: cpu += ",hv_relaxed,hv_vapic,hv_spinlocks=0x1fff,hv_time,hv_vpindex,hv_runtime,hv_synic,hv_stimer,hv_reset,hv_frequencies,hv_tlbflush,hv_ipi"
    if m["gpu"]: cpu += ",kvm=off" + (",hv_vendor_id=ararya" if win else "")
    a = ["qemu-system-x86_64", "-name", f"guest={name},process=ararya-vm", "-nodefaults", "-no-user-config", "-enable-kvm",
        "-machine", "q35,smm=on,vmport=off", "-global", "driver=cfi.pflash01,property=secure,value=on", "-global", "ICH9-LPC.disable_s3=1",
        "-cpu", cpu, "-smp", smp, "-m", f"{m['ram']}G", "-rtc", "base=localtime,driftfix=slew" if win else "base=utc", "-global", "kvm-pit.lost_tick_policy=delay",
        "-drive", f"if=pflash,format=raw,unit=0,readonly=on,file={FW}/OVMF_CODE.secboot.4m.fd", "-drive", f"if=pflash,format=raw,unit=1,file={q(at / 'vars.fd')}",
        "-chardev", f"socket,id=tpm,path={q(run / 'tpm')}", "-tpmdev", "emulator,id=tpm0,chardev=tpm", "-device", "tpm-crb,tpmdev=tpm0",
        "-drive", f"if=none,id=disk,format=raw,file={q(at / 'disk.img')},cache=none,aio=native,discard=unmap,detect-zeroes=unmap", "-device", "nvme,drive=disk,serial=ararya,bootindex=2",
        "-netdev", "user,id=net", "-device", "e1000e,netdev=net" if win else "virtio-net-pci,netdev=net",
        "-device", "qemu-xhci,id=usb", "-device", "usb-kbd,bus=usb.0", "-device", "usb-mouse,bus=usb.0" if m["games"] else "usb-tablet,bus=usb.0",
        "-audiodev", "pipewire,id=snd,out.name=" + q(name), "-device", "ich9-intel-hda", "-device", "hda-duplex,audiodev=snd",
        "-device", "virtio-serial-pci", "-chardev", "qemu-vdagent,id=clip,name=vdagent,clipboard=on", "-device", "virtserialport,chardev=clip,name=com.redhat.spice.0",
        "-object", "rng-random,id=rng,filename=/dev/urandom", "-device", "virtio-rng-pci,rng=rng",
        "-qmp", f"unix:{q(run / 'qmp')},server=on,wait=off", "-pidfile", str(run / "pid"),
        "-device", "ide-cd,bus=ide.0,id=cd,bootindex=1" + (",drive=iso" if m["iso"] else "")]
    if m["iso"]: a += ["-drive", f"if=none,id=iso,media=cdrom,readonly=on,file={q(m['iso'])}"]
    a += ["-device", "VGA,vgamem_mb=64,xres=1600,yres=900"] if win else ["-device", "virtio-vga-gl"]
    show = "gtk,gl=on,show-cursor=on,zoom-to-fit=on,show-menubar=off"
    a += ["-display", show + (",full-screen=on" if m["full"] else "")]
    if m["gpu"]:
        a += ["-device", "pcie-root-port,id=gpu,chassis=9,slot=9"]
        for i, p in enumerate(c["parts"]): a += ["-device", f"vfio-pci,host={p},bus=gpu,addr=0.{i}" + (",multifunction=on" if i == 0 and len(c["parts"]) > 1 else "")]
    return a


def start(name):
    m = clean(read(name)) | {"fresh": read(name).get("fresh", True)}
    if alive(name): raise Stop("It is already running")
    if not os.access("/dev/kvm", os.R_OK | os.W_OK): raise Stop("Virtualization is off. Turn on VT-x or SVM in the BIOS")
    if m["ram"] * GB > free() - GB // 2: raise Stop(f"It wants {m['ram']} GB of memory and {free() / GB:.1f} GB is free. Close something, or give it less")
    c = card() if m["gpu"] else None
    if c:
        if c["state"] != "ready": raise Stop("The graphics card is still with Linux. Set it aside on the Graphics card page first")
        if not c["user"]: raise Stop(c["why"])
        limit = resource.getrlimit(resource.RLIMIT_MEMLOCK)[0]
        if 0 <= limit < (m["ram"] + 1) * GB: raise Stop("Log out and in once, so the new memory limit counts")
        for f in ROOT.glob("*/machine.json"):
            if f.parent.name != name and alive(f.parent.name) and read(f.parent.name)["gpu"]: raise Stop(f"{f.parent.name} is using the graphics card right now")
    run = RUN / name
    if len(str(run / "tpm")) > 100: raise Stop("The name is too long")
    shutil.rmtree(run, ignore_errors=True); run.mkdir(parents=True, mode=0o700)
    (ROOT / name / "tpm").mkdir(exist_ok=True)
    subprocess.run(["swtpm", "socket", "--tpm2", "--tpmstate", f"dir={ROOT / name / 'tpm'}", "--ctrl", f"type=unixio,path={run / 'tpm'}", "--terminate", "--daemon"], check=True, capture_output=True)
    log = open(run / "log", "w")
    env = os.environ | {"GDK_BACKEND": "wayland" if os.environ.get("WAYLAND_DISPLAY") else "x11"}
    p = subprocess.Popen(command(name, m, run, c), stdin=subprocess.DEVNULL, stdout=log, stderr=log, start_new_session=True, env=env)
    t = time.time()
    while time.time() - t < 30:
        if p.poll() is not None:
            said = [l for l in text(run / "log").splitlines() if "warning" not in l.lower()]
            raise Stop("It did not start: " + re.sub(r"^qemu-system-x86_64: ", "", said[-1] if said else "no reason given")[:220])
        with contextlib.suppress(OSError, ValueError, Stop):
            ask(name, {"execute": "query-status"}); break
        time.sleep(.2)
    else: p.kill(); raise Stop("It did not answer in time")
    # Windows discs wait for a key before they boot
    if m["fresh"] and m["iso"] and m["kind"].startswith("windows"):
        for _ in range(14):
            time.sleep(.8)
            if not alive(name): break
            with contextlib.suppress(OSError, ValueError, Stop):
                ask(name, {"execute": "send-key", "arguments": {"keys": [{"type": "qcode", "data": "spc"}]}})
    if m["fresh"]: write(name, m | {"fresh": False})


def main():
    what, name, more = (sys.argv[1:] + ["", "", ""])[:3]
    if what == "list": return print(json.dumps(listing()))
    if what == "create": create(name, json.loads(more))
    elif what == "set":
        if alive(name): raise Stop("Shut the machine down first")
        old = read(name); write(name, clean(old | json.loads(more)) | {"disk": old["disk"]})
    elif what == "start": start(name)
    elif what == "stop": read(name); ask(name, {"execute": "system_powerdown"})
    elif what == "kill":
        read(name); pid = alive(name)
        if pid: os.kill(pid, signal.SIGTERM)
    elif what == "eject":
        m = read(name)
        if alive(name): ask(name, {"execute": "eject", "arguments": {"id": "cd", "force": True}})
        write(name, m | {"iso": ""})
    elif what == "trash":
        read(name)
        if alive(name): raise Stop("Shut the machine down first")
        subprocess.run(["gio", "trash", str(ROOT / name)], check=True, capture_output=True)
    else: raise Stop("Unknown command")
    print(json.dumps({"done": True}))


if __name__ == "__main__":
    try: main()
    except (Stop, OSError, ValueError, subprocess.CalledProcessError) as e:
        print(json.dumps({"error": str(e)})); sys.exit(1)
