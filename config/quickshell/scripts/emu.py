"""Virtual machines for Ararya Emulator, on plain QEMU.
  emu.py list | create JSON | set NAME JSON | start NAME | stop NAME | kill NAME | trash NAME
  emu.py pause NAME | resume NAME | reset NAME | insert NAME ISO | eject NAME
  emu.py rename NAME NEW | copy NAME NEW | grow NAME GB
  emu.py save NAME | back NAME ID | forget NAME ID     a state to go back to; takes room only for what changes (btrfs, xfs)
  emu.py apk NAME FILE                                 puts an app on an Android machine that runs
  emu.py share NAME                                    shows the machine in virt-manager too
Android machines are in android.py. Every other machine is a folder in ~/VMs: machine.json, disk.img, vars.fd (firmware settings), tpm/, saves/.
"""
import contextlib, json, os, re, resource, shutil, signal, socket, subprocess, sys, time, tempfile
from pathlib import Path
from xml.sax.saxutils import escape

sys.path.insert(0, str(Path(__file__).resolve().parent))
from parts import confined

HOME = Path.home()
ROOT = Path(os.environ.get("ARARYA_VMS") or HOME / "VMs")
RUN = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}") / "ararya-vm"
def firmware():
    """(UEFI that keeps its settings safe, an empty copy of those settings), wherever the distribution has them. QEMU brings a pair of its own"""
    own = Path(shutil.which("qemu-system-x86_64") or "/usr/bin/qemu").resolve().parent.parent / "share/qemu"
    more = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share") / "ararya/more/share/qemu"        # the QEMU that came from Nix, also when another one is in front
    for d, code, kept in (("/usr/share/edk2/x64", "OVMF_CODE.secboot.4m.fd", "OVMF_VARS.4m.fd"), ("/usr/share/OVMF", "OVMF_CODE_4M.secboot.fd", "OVMF_VARS_4M.fd"), ("/usr/share/edk2/ovmf", "OVMF_CODE.secboot.fd", "OVMF_VARS.fd"),
            (own, "edk2-x86_64-secure-code.fd", "edk2-i386-vars.fd"), ("/usr/share/qemu", "edk2-x86_64-secure-code.fd", "edk2-i386-vars.fd"), (more, "edk2-x86_64-secure-code.fd", "edk2-i386-vars.fd")):
        if (Path(d) / code).is_file() and (Path(d) / kept).is_file(): return Path(d) / code, Path(d) / kept
    return None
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


def fit(name):
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9 ._-]{0,31}", name): raise Stop("Use letters, numbers and spaces for the name")
    if (ROOT / name).exists(): raise Stop("There is already a machine with that name")
def off(name):
    m = read(name)
    if alive(name): raise Stop("Shut the machine down first")
    if virsh("domstate", name).startswith(("running", "paused")): raise Stop("It is running in virt-manager. Shut it down there first")
    return m


# ---- copies that share their blocks with the original
def twin(a, b): subprocess.run(["cp", "-a", "--reflink=always", str(a), str(b)], check=True, capture_output=True)
def cheap():
    """Can the disk with the machines do that?"""
    at = ROOT if ROOT.exists() else HOME
    a, b = at / f".ararya-{os.getpid()}", at / f".ararya-{os.getpid()}-2"
    try: a.write_bytes(b"x" * 8192); twin(a, b); return True
    except (OSError, subprocess.CalledProcessError): return False
    finally: a.unlink(missing_ok=True); b.unlink(missing_ok=True)
def state(a, b):
    """Disk, firmware settings and TPM belong together."""
    twin(a / "disk.img", b / "disk.img.new"); twin(a / "vars.fd", b / "vars.fd.new")
    if (a / "tpm").is_dir(): shutil.rmtree(b / "tpm.new", ignore_errors=True); shutil.copytree(a / "tpm", b / "tpm.new")
    (b / "disk.img.new").replace(b / "disk.img"); (b / "vars.fd.new").replace(b / "vars.fd")
    shutil.rmtree(b / "tpm", ignore_errors=True)
    if (b / "tpm.new").is_dir(): (b / "tpm.new").replace(b / "tpm")
def saves(name, of="disk.img"): return sorted((int(d.name) for d in (ROOT / name / "saves").glob("*") if d.name.isdigit() and (d / of).exists()), reverse=True)
def saved(name, i, of="disk.img"):
    if not i.isdigit() or int(i) not in saves(name, of): raise Stop("That copy is not there any more")
    return ROOT / name / "saves" / i


# ---- virt-manager, through the part of libvirt that runs as you
def libvirt(*a, t=20):
    """Into files: the first call starts a service that would keep a pipe open for minutes."""
    with tempfile.TemporaryFile("w+") as o, tempfile.TemporaryFile("w+") as e:
        code = subprocess.run(["virsh", "-q", "-c", "qemu:///session", *a], stdin=subprocess.DEVNULL, stdout=o, stderr=e, timeout=t, env=dict(os.environ, LC_ALL="C")).returncode
        o.seek(0); e.seek(0); return code, o.read().strip(), e.read().strip()
def virsh(*a):
    if not shutil.which("virsh"): return ""
    try: code, said, _ = libvirt(*a)
    except subprocess.TimeoutExpired: return ""
    return said if code == 0 else ""
def unshare(name): virsh("undefine", name, "--keep-nvram", "--keep-tpm")
def share(name):
    m = clean(off(name)); at, win = ROOT / name, m["kind"].startswith("windows")
    if not shutil.which("virsh"): raise Stop("Set up virt-manager first, on its own page")
    if m["gpu"]: raise Stop("A machine with the real graphics card runs only from here. Turn that off first")
    (at / "tpm").mkdir(exist_ok=True); cores = max(1, m["cpus"] // 2); p = lambda x: escape(str(x), {"'": "&apos;"})
    hv = "<hyperv mode='custom'><relaxed state='on'/><vapic state='on'/><spinlocks state='on' retries='8191'/><vpindex state='on'/><synic state='on'/><stimer state='on'/></hyperv>" if win else ""
    xml = f"""<domain type='kvm'><name>{p(name)}</name><title>{p(name)} (Ararya Emulator)</title><memory unit='GiB'>{m['ram']}</memory><vcpu>{cores * 2}</vcpu>
<os><type arch='x86_64' machine='q35'>hvm</type><loader readonly='yes' secure='yes' type='pflash'>{p(firmware()[0])}</loader><nvram>{p(at / 'vars.fd')}</nvram><bootmenu enable='yes'/></os>
<features><acpi/><apic/>{hv}<smm state='on'/><vmport state='off'/></features><cpu mode='host-passthrough' migratable='off'><topology sockets='1' cores='{cores}' threads='2'/></cpu>
<clock offset='{'localtime' if win else 'utc'}'>{"<timer name='hypervclock' present='yes'/>" if win else ''}</clock><devices>
<disk type='file' device='disk'><driver name='qemu' type='raw' cache='none' io='native' discard='unmap'/><source file='{p(at / 'disk.img')}'/><target dev='nvme0n1' bus='nvme'/><serial>ararya</serial><boot order='2'/></disk>
<disk type='file' device='cdrom'><driver name='qemu' type='raw'/>{f"<source file='{p(m['iso'])}'/>" if m['iso'] else ''}<target dev='sda' bus='sata'/><readonly/><boot order='1'/></disk>
{f"<interface type='user'><model type='{'virtio' if m['kind'] == 'linux' else 'e1000e'}'/></interface>" if m['net'] else ''}
<tpm model='tpm-crb'><backend type='emulator' version='2.0'><source type='dir' path='{p(at / 'tpm')}'/></backend></tpm>
<controller type='usb' model='qemu-xhci'/><input type='tablet' bus='usb'/><input type='keyboard' bus='usb'/><graphics type='spice' autoport='yes'/><video><model type='{'virtio' if m['kind'] == 'linux' else 'vga'}'/></video>
<sound model='ich9'/><channel type='spicevmc'><target type='virtio' name='com.redhat.spice.0'/></channel><redirdev bus='usb' type='spicevmc'/><rng model='virtio'><backend model='random'>/dev/urandom</backend></rng>
</devices></domain>"""
    unshare(name)
    f = at / "libvirt.xml"; f.write_text(xml)
    try: code, _, wrong = libvirt("define", str(f), t=60)
    except subprocess.TimeoutExpired: raise Stop("libvirt does not answer. Restart the computer and try again")
    finally: f.unlink(missing_ok=True)
    if code: raise Stop("virt-manager did not take it: " + (wrong or "no reason given").removeprefix("error: ").splitlines()[-1][:200])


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


def droid():
    """android.py, which uses this file too"""
    here = str(Path(__file__).resolve().parent)
    if here not in sys.path: sys.path.insert(0, here)
    import android; android.E = sys.modules[__name__]; return android


def listing():
    out = []; shared = virsh("list", "--all", "--name").splitlines()
    for f in sorted(ROOT.glob("*/machine.json")):
        name = f.parent.name
        with contextlib.suppress(Stop, OSError, ValueError):
            m = read(name)
            if m["kind"] == "android": out.append(droid().row(name, m)); continue
            disk = f.parent / "disk.img"
            on = bool(alive(name)); paused = False
            if on:
                with contextlib.suppress(OSError, ValueError, KeyError): paused = ask(name, {"execute": "query-status"})["status"] == "paused"
            out.append({"share": "", "net": True} | m | dict(name=name, on=on, paused=paused, saves=saves(name), shared=name in shared, used=disk.stat().st_blocks * 512 if disk.exists() else 0))
    need = [p for p in ("qemu-system-x86_64", "swtpm") if not shutil.which(p)] + ([] if firmware() else ["edk2-ovmf"])
    at = ROOT if ROOT.exists() else HOME
    return dict(machines=out, cheap=cheap(), at=str(ROOT), isos=isos(), card=card(), missing=need, kvm=os.access("/dev/kvm", os.R_OK | os.W_OK),
        ram=ram(), free=free(), cpus=os.cpu_count(), room=shutil.disk_usage(at).free, limit=resource.getrlimit(resource.RLIMIT_MEMLOCK)[0])


def clean(m, new=False):
    top = ram() // GB
    kind = m.get("kind", "linux")
    if kind not in ("windows11", "windows10", "linux", "other"): raise Stop("Unknown kind of system")
    iso = m.get("iso") or ""
    if iso and not Path(iso).is_file():
        if new: raise Stop("That ISO file is not there any more")
        iso = ""                          # an old machine starts from its disk
    folder = str(m.get("share") or "")
    if folder and (kind != "linux" or not Path(folder).is_dir()): folder = ""
    return dict(share=folder, net=bool(m.get("net", True)), kind=kind, ram=max(1, min(top - 2, int(m.get("ram", 4)))), cpus=max(1, min(os.cpu_count(), int(m.get("cpus", 2)))),
        gpu=bool(m.get("gpu")), games=bool(m.get("games")), full=bool(m.get("full")), iso=iso, disk=max(8, min(4000, int(m.get("disk", 64)))), fresh=bool(m.get("fresh", True)))


def create(name, m):
    m = clean(m, True)
    fit(name); at = ROOT / name
    if not m["iso"]: raise Stop("Choose an ISO file first")
    if not firmware(): raise Stop("The firmware is missing. Install edk2-ovmf first")
    ROOT.mkdir(parents=True, exist_ok=True)
    if shutil.disk_usage(ROOT).free < 12 * GB: raise Stop("The disk is almost full. A new system needs at least 12 GB")
    at.mkdir(mode=0o700)               # what is in a machine is for you alone
    try:
        subprocess.run(["chattr", "+C", str(at)], capture_output=True)       # btrfs: no copy-on-write for disk images
        with open(at / "disk.img", "wb") as f: f.truncate(m["disk"] * GB)      # takes room only as it fills up
        shutil.copyfile(firmware()[1], at / "vars.fd")
        write(name, m)
    except OSError as e:
        shutil.rmtree(at); raise Stop(f"Could not make the disk: {e}")


def command(name, m, run, c=None):
    """The QEMU call for a machine, as a list."""
    at, win = ROOT / name, m["kind"].startswith("windows")
    plain = m["kind"] != "linux"          # Linux has the drivers for the fast devices built in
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
        "-drive", f"if=pflash,format=raw,unit=0,readonly=on,file={q(firmware()[0])}", "-drive", f"if=pflash,format=raw,unit=1,file={q(at / 'vars.fd')}",
        "-chardev", f"socket,id=tpm,path={q(run / 'tpm')}", "-tpmdev", "emulator,id=tpm0,chardev=tpm", "-device", "tpm-crb,tpmdev=tpm0",
        "-drive", f"if=none,id=disk,format=raw,file={q(at / 'disk.img')},cache=none,aio=native,discard=unmap,detect-zeroes=unmap", "-device", "nvme,drive=disk,serial=ararya,bootindex=2",
        "-device", "qemu-xhci,id=usb", "-device", "usb-kbd,bus=usb.0", "-device", "usb-mouse,bus=usb.0" if m["games"] else "usb-tablet,bus=usb.0",
        "-audiodev", "pipewire,id=snd,out.name=" + q(name), "-device", "ich9-intel-hda", "-device", "hda-duplex,audiodev=snd",
        "-device", "virtio-serial-pci", "-chardev", "qemu-vdagent,id=clip,name=vdagent,clipboard=on", "-device", "virtserialport,chardev=clip,name=com.redhat.spice.0",
        "-object", "rng-random,id=rng,filename=/dev/urandom", "-device", "virtio-rng-pci,rng=rng",
        "-qmp", f"unix:{q(run / 'qmp')},server=on,wait=off", "-pidfile", str(run / "pid"),
        "-device", "ide-cd,bus=ide.0,id=cd,bootindex=1" + (",drive=iso" if m["iso"] else "")]
    if m["iso"]: a += ["-drive", f"if=none,id=iso,media=cdrom,readonly=on,file={q(m['iso'])}"]
    a += ["-netdev", "user,id=net", "-device", "e1000e,netdev=net" if plain else "virtio-net-pci,netdev=net"] if m["net"] else ["-nic", "none"]
    if m["share"]: a += ["-virtfs", f"local,path={q(m['share'])},mount_tag=shared,security_model=mapped-xattr,id=shared"]
    a += ["-device", "VGA,vgamem_mb=64,xres=1600,yres=900"] if plain else ["-device", "virtio-vga-gl"]
    show = "gtk,gl=on,show-cursor=on,zoom-to-fit=on,show-menubar=off"
    a += ["-display", show + (",full-screen=on" if m["full"] else "")]
    if m["gpu"]:
        a += ["-device", "pcie-root-port,id=gpu,chassis=9,slot=9"]
        for i, p in enumerate(c["parts"]): a += ["-device", f"vfio-pci,host={p},bus=gpu,addr=0.{i}" + (",multifunction=on" if i == 0 and len(c["parts"]) > 1 else "")]
    return a


def start(name):
    m = clean(read(name)) | {"fresh": read(name).get("fresh", True)}
    if alive(name): raise Stop("It is already running")
    if virsh("domstate", name).startswith(("running", "paused")): raise Stop("It is running in virt-manager. Shut it down there first")
    if not os.access("/dev/kvm", os.R_OK | os.W_OK): raise Stop("Virtualization is off. Turn on VT-x or SVM in the BIOS")
    if not firmware(): raise Stop("The firmware is missing. Install edk2-ovmf first")
    if m["ram"] * GB > free() - GB // 2: raise Stop(f"It wants {m['ram']} GB of memory and {free() / GB:.1f} GB is free. Close something, or give it less")
    if not (ROOT / name / "disk.img").is_file(): raise Stop("The disk of this machine is gone")
    if shutil.disk_usage(ROOT).free < GB: raise Stop("Less than 1 GB is free on this computer. Make room first, or the machine can lose what it writes")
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
    subprocess.run([str(confined.free("swtpm", ROOT / ".programs")), "socket", "--tpm2", "--tpmstate", f"dir={ROOT / name / 'tpm'}", "--ctrl", f"type=unixio,path={run / 'tpm'}", "--terminate", "--daemon", "--pid", f"file={run / 'swtpm.pid'}"], check=True, capture_output=True)
    log = open(run / "log", "w")
    env = os.environ | {"GDK_BACKEND": "wayland" if os.environ.get("WAYLAND_DISPLAY") else "x11"}
    def chip():
        """the TPM waits for a machine that never came"""
        with contextlib.suppress(OSError, ValueError):
            n = int(text(run / "swtpm.pid"))
            if b"swtpm" in Path(f"/proc/{n}/cmdline").read_bytes(): os.kill(n, signal.SIGTERM)
    p = subprocess.Popen(command(name, m, run, c), stdin=subprocess.DEVNULL, stdout=log, stderr=log, start_new_session=True, env=env)
    t = time.time()
    while time.time() - t < 30:
        if p.poll() is not None:
            chip()
            said = [l for l in text(run / "log").splitlines() if "warning" not in l.lower()]
            if any("write\" lock" in l for l in said): raise Stop("Its disk is in use. Is it running in virt-manager?")
            raise Stop("It did not start: " + re.sub(r"^qemu-system-x86_64: ", "", said[-1] if said else "no reason given")[:220])
        with contextlib.suppress(OSError, ValueError, Stop):
            ask(name, {"execute": "query-status"}); break
        time.sleep(.2)
    else: p.kill(); chip(); raise Stop("It did not answer in time")
    # Windows discs wait for a key before they boot
    if m["fresh"] and m["iso"] and m["kind"].startswith("windows"):
        for _ in range(14):
            time.sleep(.8)
            if not alive(name): break
            with contextlib.suppress(OSError, ValueError, Stop):
                ask(name, {"execute": "send-key", "arguments": {"keys": [{"type": "qcode", "data": "spc"}]}})
    if m["fresh"]: write(name, m | {"fresh": False})


def more_gpu(name): return read(name)["gpu"]
def main():
    what, name, more = (sys.argv[1:] + ["", "", ""])[:3]
    if what == "list": return print(json.dumps(listing()))
    if what == "create" and json.loads(more).get("kind") == "android" or what != "create" and read(name)["kind"] == "android":
        a = droid()
        try: a.create(name, json.loads(more)) if what == "create" else a.handle(what, name, more)
        except a.Stop as e: raise Stop(str(e))
    elif what == "create": create(name, json.loads(more))
    elif what == "set":
        old = off(name); write(name, clean(old | json.loads(more)) | {"disk": old["disk"]})
        if name in virsh("list", "--all", "--name").splitlines(): unshare(name) if more_gpu(name) else share(name)
    elif what == "start": start(name)
    elif what == "stop": read(name); ask(name, {"execute": "system_powerdown"})
    elif what == "kill":
        read(name); pid = alive(name)
        if pid: os.kill(pid, signal.SIGTERM)
    elif what == "eject":
        m = read(name)
        if alive(name): ask(name, {"execute": "eject", "arguments": {"id": "cd", "force": True}})
        write(name, m | {"iso": ""})
    elif what == "insert":
        m = read(name)
        if not Path(more).is_file(): raise Stop("That ISO file is not there any more")
        if alive(name): ask(name, {"execute": "blockdev-change-medium", "arguments": {"id": "cd", "filename": more, "format": "raw", "force": True}})
        write(name, m | {"iso": more, "fresh": not alive(name)})
    elif what in ("pause", "resume", "reset"): read(name); ask(name, {"execute": {"pause": "stop", "resume": "cont", "reset": "system_reset"}[what]})
    elif what == "rename":
        off(name); fit(more); again = name in virsh("list", "--all", "--name").splitlines(); unshare(name); (ROOT / name).rename(ROOT / more)
        if again: share(more)
    elif what == "copy":
        m = off(name); fit(more); at = ROOT / more; at.mkdir()
        try: subprocess.run(["chattr", "+C", str(at)], capture_output=True); state(ROOT / name, at); write(more, m | {"gpu": False})
        except (OSError, subprocess.CalledProcessError): shutil.rmtree(at); raise Stop("This disk can not make a copy without doubling the room it takes")
    elif what == "grow":
        m = off(name); gb = int(more)
        if not m["disk"] < gb <= 4000: raise Stop("A disk can only grow")
        os.truncate(ROOT / name / "disk.img", gb * GB); write(name, m | {"disk": gb})
    elif what == "save":
        m = off(name); at = ROOT / name / "saves" / str(int(time.time())); at.mkdir(parents=True, mode=0o700)
        try: state(ROOT / name, at); (at / "machine.json").write_text(json.dumps(m))
        except (OSError, subprocess.CalledProcessError): shutil.rmtree(at); raise Stop("This disk can not keep copies without doubling the room they take")
    elif what == "back":
        m = off(name); at = saved(name, more); state(at, ROOT / name); write(name, m | {"disk": json.loads(text(at / "machine.json", "{}")).get("disk", m["disk"])})
    elif what == "forget": read(name); shutil.rmtree(saved(name, more))
    elif what == "share": share(name)
    elif what == "trash":
        off(name); unshare(name)
        subprocess.run(["gio", "trash", str(ROOT / name)], check=True, capture_output=True)
    else: raise Stop("Unknown command")
    print(json.dumps({"done": True}))


if __name__ == "__main__":
    try: main()
    except (Stop, OSError, ValueError, subprocess.CalledProcessError) as e:
        print(json.dumps({"error": str(e)})); sys.exit(1)
