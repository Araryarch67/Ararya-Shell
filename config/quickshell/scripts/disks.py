#!/usr/bin/env python3
"""Partitions for Ararya Disks.
  disks.py list          disks, partitions and free space (JSON, needs no rights)
  disks.py apply PLAN    carry out a plan (JSON); run as root through pkexec
  disks.py mount DEV [ro] | unmount DEV | unlock DEV      until the computer is switched off, done by udisks; a password comes on stdin
  disks.py always DEV on|ro|off      at every start, in /etc/fstab; run as root through pkexec
Nothing is written before the whole plan was checked against the disk as it is now: the disk and every
partition must still be the ones the user saw, partitions in use can not be erased, and nothing may overlap.
The old partition table is saved in /var/backups/ararya-disks first."""
import json, os, pwd, re, shutil, signal, subprocess, sys, tempfile, time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from parts import mounts

# also where NixOS and Guix System keep them
TOOLS = "/usr/bin:/usr/sbin:/bin:/sbin:/run/current-system/sw/bin:/run/current-system/sw/sbin:/run/current-system/profile/bin:/run/current-system/profile/sbin"
SECTOR, MIB = 512, 2048                 # sizes and places are in sectors of 512 bytes
LINUX, BASIC = "0FC63DAF-8483-4772-8E79-3D69D8477DE4", "EBD0A0A2-B9E5-4433-87C0-68B6B72699C7"
ESP = "c12a7328-f81f-11d2-ba4b-00a0c93ec93b"
GROWS = {"btrfs", "ext2", "ext3", "ext4", "xfs"}
ROOM = os.environ.get("ARARYA_ROOM") or "/mnt"
OURS = ("/run/media/", "/media/", "/mnt/", ROOM + "/")          # places people mount things themselves
MAKE = {   # name: program, arguments, type for GPT
    "btrfs": ("mkfs.btrfs", ["-f", "-L"], LINUX), "ext4": ("mkfs.ext4", ["-F", "-q", "-L"], LINUX), "xfs": ("mkfs.xfs", ["-f", "-L"], LINUX),
    "fat32": ("mkfs.fat", ["-F", "32", "-n"], BASIC), "exfat": ("mkfs.exfat", ["-L"], BASIC), "ntfs": ("mkfs.ntfs", ["-Q", "-L"], BASIC)}


FSTAB, MARK = os.environ.get("ARARYA_FSTAB") or "/etc/fstab", "# Ararya Disks: "
KEEPS = {"ntfs", "exfat", "vfat", "btrfs", "ext2", "ext3", "ext4", "xfs"}          # can be there at every start


class Stop(Exception): pass


class Dirty(Stop): pass


# only root can read a disk. Everybody else asks udev, which the lsblk of Alpine can not do, but the one from Nix can
def run(*cmd, stdin=None):
    r = subprocess.run(cmd, input=stdin, capture_output=True, text=True, env={"PATH": os.environ.get("ARARYA_PATH") or (f"{Path.home()}/.local/share/ararya/desktop/bin:" if os.geteuid() else "") + TOOLS, "LC_ALL": "C", **({"W": os.environ["W"]} if "ARARYA_PATH" in os.environ else {})})
    if r.returncode:
        said = [l.strip() for l in (r.stderr or r.stdout).splitlines() if l.strip() and "dmesg(1)" not in l]
        raise Stop(f"{cmd[0]}: {said[-1] if said else 'failed'}")
    return r.stdout


def plain(text):
    """a name from a disk is somebody else's text: no line breaks, nothing invisible"""
    return " ".join("".join(c if c.isprintable() else " " for c in text or "").split())


def every(node):
    yield node
    for c in node.get("children") or []: yield from every(c)


def read(path):
    try: return Path(path).read_text()
    except OSError: return ""


def health():
    """What the disks say about themselves, asked through udisks: serial number -> state in words, temperature, hours"""
    try: got = json.loads(subprocess.run(["busctl", "--json=short", "--timeout=3", "call", "org.freedesktop.UDisks2", "/org/freedesktop/UDisks2", "org.freedesktop.DBus.ObjectManager", "GetManagedObjects"], capture_output=True, text=True, timeout=5).stdout)["data"][0]
    except (OSError, ValueError, LookupError, subprocess.SubprocessError): return {}
    out = {}
    for faces in got.values():
        name = faces.get("org.freedesktop.UDisks2.Drive", {}).get("Serial", {}).get("data", "").strip()
        if not name: continue
        ata, nvme = (faces.get("org.freedesktop.UDisks2." + n, {}) for n in ("Drive.Ata", "NVMe.Controller"))
        val = lambda d, k: d.get(k, {}).get("data")
        if val(nvme, "SmartUpdated"):
            bad = [w for w in val(nvme, "SmartCriticalWarning") or []]
            out[name] = {"ok": not bad, "warm": round(val(nvme, "SmartTemperature") - 273) if val(nvme, "SmartTemperature") else None, "hours": val(nvme, "SmartPowerOnHours"),
                "word": "" if not bad else "It is running out of spare space" if "spare" in bad else "It is too hot" if "temperature" in bad else "It can only be read now" if "readonly" in bad else "It reports that it wears out"}
        elif val(ata, "SmartUpdated"):
            worn = val(ata, "SmartNumBadSectors") or 0
            out[name] = {"ok": not val(ata, "SmartFailing") and worn < 1, "warm": round(val(ata, "SmartTemperature") - 273.15) if val(ata, "SmartTemperature") else None, "hours": (val(ata, "SmartPowerOnSeconds") or 0) // 3600,
                "word": "It says it will fail soon" if val(ata, "SmartFailing") else f"{worn} damaged spots were found" if worn > 0 else ""}
    return out


def booted():
    """PARTUUID the firmware started this computer from"""
    try: text = run("efibootmgr")
    except (Stop, OSError): return ""
    now = re.search(r"^BootCurrent: (\w+)", text, re.M)
    line = now and re.search(rf"^Boot{now[1]}\*?.*?GPT,([0-9a-fA-F-]{{36}})", text, re.M)
    return line[1].lower() if line else ""


def serial(name):
    """from udev itself, where lsblk was built without it"""
    said = dict(l[2:].split("=", 1) for l in read(f"/run/udev/data/b{read(f'/sys/class/block/{name}/dev').strip()}").splitlines() if l.startswith("E:") and "=" in l)
    return said.get("ID_SERIAL_SHORT") or said.get("ID_SERIAL") or read(f"/sys/class/block/{name}/serial").strip() or read(f"/sys/class/block/{name}/device/serial").strip()


def snapshot():
    cols = "NAME,PATH,TYPE,SIZE,START,FSTYPE,LABEL,PARTLABEL,PARTTYPE,PARTUUID,PTUUID,PTTYPE,MOUNTPOINTS,FSUSED,MODEL,SERIAL,TRAN,RM,RO,UUID,PARTN,LOG-SEC"
    try: data = json.loads(run("lsblk", "-J", "-b", "-o", cols))["blockdevices"]
    except Stop as e:
        if "unknown column" not in str(e): raise
        # util-linux before 2.39 leaves two of them to the kernel
        data = json.loads(run("lsblk", "-J", "-b", "-o", cols.replace("START,", "").replace("PARTN,", "")))["blockdevices"]
        for p in (x for d in data for x in every(d)): at = Path("/sys/class/block") / p["name"]; p["start"], p["partn"] = (int(read(at / f) or 0) for f in ("start", "partition"))
    kept = ours()
    table = [l.split()[0] for l in read(FSTAB).splitlines() if l.strip() and not l.lstrip().startswith("#")]
    table += [os.path.realpath(t) for t in table if t.startswith("/dev/")]          # also /dev/disk/by-uuid/... and the like
    start = booted()
    multi = {p.name for d in Path("/sys/fs/btrfs").glob("*/devices") for p in d.iterdir()} if Path("/sys/fs/btrfs").exists() else set()
    disks = []
    for d in data:
        if d["type"] != "disk" or not d["size"] or d["name"].startswith(("zram", "ram", "nbd", "fd")): continue
        total = d["size"] // SECTOR
        parts = []
        for p in d.get("children") or []:
            if p["type"] != "part": continue
            mounts = [m for x in every(p) for m in x["mountpoints"] if m]
            names = {p["path"], f"UUID={p['uuid']}", f"PARTUUID={p['partuuid']}", f"LABEL={p['label']}", f"PARTLABEL={p['partlabel']}"}
            lock = ("Used as swap right now" if "[SWAP]" in mounts else
                    "Your system runs from here" if "/" in mounts else
                    "Your system uses it" if any(not m.startswith(OURS) for m in mounts) else
                    "Something inside it is open" if p.get("children") else
                    "It belongs together with other disks (RAID, LVM or ZFS)" if p["fstype"] in ("LVM2_member", "linux_raid_member", "zfs_member") else
                    "It is part of a larger volume that is in use" if p["name"] in multi and not mounts else
                    "This computer starts from here" if start and (p["partuuid"] or "").lower() == start else
                    "The computer opens it at every start" if any(t.replace('"', "") in names for t in table) else "")
            parts.append({"n": p["partn"], "path": p["path"], "start": p["start"], "size": p["size"] // SECTOR, "fs": p["fstype"] or "", "label": plain(p["label"] or p["partlabel"]),
                "uuid": p["uuid"] or "", "partuuid": p["partuuid"] or "", "esp": (p["parttype"] or "").lower() == ESP, "used": int(p["fsused"]) if p["fsused"] else None,
                "mounts": mounts, "always": kept.get(p["uuid"], ""), "keeps": p["fstype"] in KEEPS and bool(p["uuid"]), "lock": lock, "grows": p["fstype"] in GROWS})
        parts.sort(key=lambda p: p["start"])
        fixed = ("Read only" if d["ro"] else "Uses the whole disk without partitions" if not parts and (d["fstype"] or any(m for m in d["mountpoints"])) else
                 "Has no partition table" if not d["pttype"] else "Uses an old MBR table, so partitions can only be formatted" if d["pttype"] != "gpt" else
                 "Has 4K sectors, which are not supported yet" if d["log-sec"] != SECTOR else "")
        disks.append({"path": d["path"], "name": plain(d["model"] or d["name"]), "serial": d["serial"] or serial(d["name"]), "ptuuid": d["ptuuid"] or "", "table": d["pttype"] or "", "size": total,
            "first": MIB, "last": (total - 34) // MIB * MIB if d["pttype"] == "gpt" else total, "bus": d["tran"] or "", "removable": bool(d["rm"]) or d["tran"] == "usb",
            "fixed": fixed, "format": d["pttype"] in ("gpt", "dos") and not d["ro"], "parts": parts})
    return {"disks": disks, "make": [k for k, v in MAKE.items() if shutil.which(v[0], path=TOOLS)]}


def check(plan):
    """Compare the plan with the disk as it is and walk through it without writing; returns the disk"""
    disk = next((d for d in snapshot()["disks"] if d["path"] == plan["disk"]["path"]), None)
    if not disk: raise Stop("The disk is gone")
    for k in ("serial", "ptuuid", "size", "table"):
        was, now = plan["disk"][k], disk[k]
        # some systems tell only root who a disk is. Then one of the two names is enough, but never none
        if was != now and (k in ("size", "table") or was and now): raise Stop(f"This is not the disk that was shown. Nothing was changed ({k}: {was or 'none'}, now {now or 'none'})")
    if not any(disk[k] and disk[k] == plan["disk"][k] for k in ("serial", "ptuuid")) and any(disk[k] for k in ("serial", "ptuuid")): raise Stop("This is not the disk that was shown. Nothing was changed")
    keys = ("n", "start", "size", "fs", "uuid", "partuuid")
    seen = {p["n"]: p for p in plan["disk"]["parts"]}
    if [[p[k] if k not in ("uuid", "partuuid") or seen.get(p["n"], p)[k] else "" for k in keys] for p in disk["parts"]] != [[p[k] for k in keys] for p in plan["disk"]["parts"]]: raise Stop("The disk changed in the meantime. Nothing was changed")
    if not plan["ops"]: raise Stop("The plan is empty")
    now = {p["n"]: dict(p) for p in disk["parts"]}

    def free(start, size, but=None):
        end = start + size
        if start < disk["first"] or end > disk["last"] or start % MIB or size < 8 * MIB: raise Stop("A partition would not fit")
        if any(p["start"] < end and start < p["start"] + p["size"] for n, p in now.items() if n != but): raise Stop("Partitions would overlap")
    for i, op in enumerate(plan["ops"]):
        do = op["do"]
        if any(type(op[k]) is not int for k in ("n", "start", "size") if op.get(k) is not None): raise Stop("The plan can not be read")
        if do not in ("delete", "format", "create", "grow"): raise Stop("Unknown step")
        if disk["fixed"] and not (do == "format" and disk["format"]): raise Stop(disk["fixed"])
        if do != "create" and op["n"] not in now: raise Stop("A partition in the plan does not exist")
        if do in ("delete", "format") and now[op["n"]]["lock"]: raise Stop(f"Partition {op['n']} can not be erased: {now[op['n']]['lock'].lower()}")
        if do in ("format", "create"):
            if op["fs"] not in MAKE or not shutil.which(MAKE[op["fs"]][0], path=TOOLS): raise Stop(f"Cannot make {op['fs']} here")
            if not re.fullmatch(r"[A-Za-z0-9_][A-Za-z0-9 _-]{0,10}|", op["label"]): raise Stop("Names can have up to 11 letters, digits, spaces, - and _")
        if do == "delete": del now[op["n"]]
        elif do == "format": now[op["n"]].update(fs=op["fs"], grows=op["fs"] in GROWS)
        elif do == "create":
            free(op["start"], op["size"])
            now[f"new{i}"] = {"start": op["start"], "size": op["size"]}
        elif do == "grow":
            p = now[op["n"]]
            if not p["grows"]: raise Stop(f"{p['fs'] or 'This partition'} can not grow")
            if op["size"] <= p["size"]: raise Stop("Growing would make it smaller")
            if (p["start"] + op["size"]) % MIB: raise Stop("A partition would not fit")
            # an old partition may start off the grid; only its new end matters
            if p["start"] + op["size"] > disk["last"] or any(q["start"] < p["start"] + op["size"] and p["start"] < q["start"] + q["size"] for n, q in now.items() if n != op["n"]): raise Stop("Partitions would overlap")
            p["size"] = op["size"]
    return disk


def node(dev, n):
    base = Path("/sys/class/block") / Path(dev).name
    for _ in range(50):
        for p in base.iterdir():
            if read(p / "partition").strip() == str(n) and Path("/dev", p.name).exists(): return f"/dev/{p.name}"
        time.sleep(0.1)
    raise Stop(f"Partition {n} did not appear")


def tell(dev, n):
    """Make the kernel see partition n as the table has it now. udev may do the same at any moment, so look at the result"""
    want = next(((p["start"], p["size"]) for p in json.loads(run("sfdisk", "-J", dev))["partitiontable"].get("partitions", []) if re.search(r"\d+$", p["node"])[0] == str(n)), None)
    base = Path("/sys/class/block") / Path(dev).name

    def now():
        for p in base.iterdir():
            if read(p / "partition").strip() == str(n): return int(read(p / "start") or 0), int(read(p / "size") or 0)
    for _ in range(40):
        settle()
        have = now()
        if have == want: return
        subprocess.run(["partx", "--delete" if not want else "--update" if have else "--add", "--nr", str(n), dev], capture_output=True)
        time.sleep(0.1)
    raise Stop(f"The system does not see the change to partition {n} yet. Restart the computer before going on")


def udevadm(*a):
    if at := shutil.which("udevadm", path=TOOLS + ":/lib/udev:/usr/lib/systemd"): subprocess.run([at, *a], capture_output=True)
    else: time.sleep(1)          # Guix System has udev, but not this
def settle(): udevadm("settle", "--timeout=10")


def mounted(path): return mounts.targets(path)


def let_go(path):
    for target in mounted(path):
        try: run("umount", re.sub(r"\\x([0-9a-f]{2})", lambda m: chr(int(m[1], 16)), target))
        except Stop as e: raise reason(str(e))


class At:
    """The partition mounted somewhere private, for tools that need that"""
    def __init__(self, path): self.path = path
    def __enter__(self):
        self.dir = tempfile.mkdtemp(prefix="ararya-disks-")
        try: run("mount", self.path, self.dir)
        except Stop: os.rmdir(self.dir); raise
        return self.dir
    def __exit__(self, *_):
        subprocess.run(["umount", self.dir], capture_output=True)
        try: os.rmdir(self.dir)
        except OSError: pass


def make(path, fs, label):
    prog, args, _ = MAKE[fs]
    settle(); let_go(path)
    run("wipefs", "-a", path)
    if fs == "fat32": label = label.upper()
    run(prog, *(args + [label] if label else args[:-1]), path)
    if fs in ("btrfs", "ext4", "xfs") and "PKEXEC_UID" in os.environ:       # the user should be able to write to it
        with At(path) as at: os.chown(at, int(os.environ["PKEXEC_UID"]), int(run("id", "-g", os.environ["PKEXEC_UID"])))
    try: (Path("/sys/class/block") / os.path.basename(os.path.realpath(path)) / "uevent").write_text("change")      # so that everybody hears its new name
    except OSError: pass
    settle()


def fill(path, fs):
    """Let the filesystem use the whole partition"""
    places = mounted(path)
    if fs.startswith("ext"):
        if not places: subprocess.run(["e2fsck", "-f", "-p", path], capture_output=True)
        run("resize2fs", path)
        return
    def go(at):
        if fs == "xfs": run("xfs_growfs", at); return
        m = re.search(rf"devid\s+(\d+)\s.*path {re.escape(path)}$", run("btrfs", "filesystem", "show", at), re.M)
        run("btrfs", "filesystem", "resize", f"{m[1] if m else 1}:max", at)
    if places: go(places[0].replace("\\x20", " "))
    else:
        with At(path) as at: go(at)


def carry_out(plan, disk):
    dev = disk["path"]
    keep = Path("/var/backups/ararya-disks")
    keep.mkdir(parents=True, exist_ok=True, mode=0o700)
    (keep / f"{Path(dev).name}-{time.strftime('%Y%m%d-%H%M%S')}.sfdisk").write_text(run("sfdisk", "-d", dev))
    kind = {p["n"]: p["fs"] for p in disk["parts"]}
    esp = {p["n"] for p in disk["parts"] if p["esp"]}
    quiet = ["--no-reread", "--no-tell-kernel", "--force"]
    for i, op in enumerate(plan["ops"]):
        say(step=i, state="run")
        do, n = op["do"], op.get("n")
        if do == "delete":
            let_go(node(dev, n))
            run("sfdisk", *quiet, "--delete", dev, str(n))
            tell(dev, n)
        elif do == "format":
            path = node(dev, n)
            make(path, op["fs"], op["label"])
            if disk["table"] == "gpt" and n not in esp: run("sfdisk", *quiet, "--part-type", dev, str(n), MAKE[op["fs"]][2])
            kind[n] = op["fs"]
        elif do == "create":
            def numbers(): return {p["node"] for p in json.loads(run("sfdisk", "-J", dev))["partitiontable"].get("partitions", [])}
            old = numbers()
            run("sfdisk", *quiet, "--wipe-partitions", "never", "--append", dev, stdin=f"start={op['start']}, size={op['size']}, type={MAKE[op['fs']][2]}\n")
            n = int(re.search(r"\d+$", (numbers() - old).pop())[0])
            tell(dev, n)
            make(node(dev, n), op["fs"], op["label"])
        elif do == "grow":
            path = node(dev, n)
            start = next(p["start"] for p in disk["parts"] if p["n"] == n)
            run("sfdisk", *quiet, "-N", str(n), dev, stdin=f"start={start}, size={op['size']}\n")
            tell(dev, n)
            fill(path, kind[n])
        settle()
        say(step=i, state="ok")


def ours():
    """what was put in fstab here: uuid -> on or ro"""
    lines, out = read(FSTAB).splitlines(), {}
    for a, b in zip(lines, lines[1:]):
        f = b.split()
        if a.startswith(MARK) and len(f) > 3 and f[0].startswith("UUID="): out[f[0][5:]] = "ro" if "ro" in f[3].split(",") else "on"
    return out


def udisks(*a, stdin=None):
    r = subprocess.run(["udisksctl", *a], capture_output=True, text=True, env={**os.environ, "LC_ALL": "C"}, **({"input": stdin} if stdin is not None else {"stdin": subprocess.DEVNULL}))
    return r.returncode, (r.stdout + r.stderr).strip()


def reason(text, fs=""):
    """what went wrong, in words that help"""
    if re.search(r"NotAuthorized|not authorized|dismissed", text, re.I): return Stop("Not authorised. Nothing was changed")
    if fs == "ntfs" and re.search(r"dirty|hibernat|unclean|read-only|bad superblock|wrong fs type|can't read superblock", text, re.I) and "unknown filesystem" not in text: return Dirty("Windows did not shut down completely, so writing to it could damage files. In Windows, switch off Fast Startup and shut down once. Until then it can be opened for reading")
    if re.search(r"unknown filesystem type|NotSupported", text): return Stop("The running system can not read this kind of partition yet. If you updated since the last start, restart the computer first")
    if "busy" in text: return Stop("Something still uses it. Close its files first")
    if re.search(r"No key available|Operation not permitted|passphrase", text): return Stop("That is not the password")
    last = next((l for l in reversed(text.splitlines()) if l.strip() and "dmesg(1)" not in l), "That did not work")
    return Stop(re.sub(r"^Error [\w ]+ /dev/\S+: |GDBus\.Error:[\w.]+: ", "", last).strip())


def part_of(dev):
    p = next(((d, p) for d in snapshot()["disks"] for p in d["parts"] if p["path"] == dev), None)
    if not p: raise Stop("This partition is not there any more")
    return p


def mount_now(dev, ro=False):
    _, p = part_of(dev)
    if p["mounts"]: return p["mounts"][0]
    code, out = udisks("mount", "-b", dev, *(["-o", "ro"] if ro else []))
    m = re.search(r" at (/.+?)\.?$", out, re.M)
    if code or not m: raise reason(out, p["fs"])
    return m[1]


def unmount_now(dev):
    _, p = part_of(dev)
    if any(not m.startswith(OURS) for m in p["mounts"]): raise Stop("The system uses it")
    for _ in p["mounts"]:
        code, out = udisks("unmount", "-b", dev)
        if code: raise reason(out)


def always(dev, how):
    """At every start. Tried first, and only written down when it worked. Without the partition the computer starts all the same (nofail)"""
    disk, p = part_of(dev); uid = int(os.environ.get("PKEXEC_UID") or os.getuid()); gid = pwd.getpwuid(uid).pw_gid; before = read(FSTAB); lines = before.splitlines()
    if how != "off" and (not p["keeps"] or p["esp"] or disk["removable"]): raise Stop("This one can not be kept")
    if how != "off" and p["lock"] and not p["always"]: raise Stop(p["lock"])
    at, out, i = "", [], 0
    while i < len(lines):                     # our own two lines for it leave, whatever comes next; nothing else is touched
        f = lines[i + 1].split() if i + 1 < len(lines) else []
        if lines[i].startswith(MARK) and f and f[0] == f"UUID={p['uuid']}": at = f[1]; i += 2; continue
        out.append(lines[i]); i += 1
    if how == "off":
        if not at: return ""
        write_fstab(before, out)
        if at in p["mounts"]:
            try: run("umount", at)
            except Stop as e: raise reason(str(e)) if "busy" not in str(e) else Stop("It stays until the next start, because something still uses it")
        try: os.rmdir(at)                     # only when it is empty
        except OSError: pass
        return ""
    if not at:
        name = re.sub(r"[^A-Za-z0-9_-]+", "-", p["label"]).strip("-")
        if not name or name.lower() == "basic-data-partition": name = "Windows" if p["fs"] == "ntfs" else Path(dev).name
        at, n = f"{ROOM}/{name}", 2
        while any(len(l.split()) > 1 and l.split()[1] == at for l in lines) or os.path.isdir(at) and os.listdir(at): at = f"{ROOM}/{name}-{n}"; n += 1
    kind = "ntfs3" if p["fs"] == "ntfs" and any(Path("/usr/lib/modules").glob("*/kernel/fs/ntfs3")) else p["fs"]
    mine = [f"uid={uid}", f"gid={gid}", "umask=022"] if p["fs"] in ("ntfs", "exfat", "vfat") else []
    # like udisks: nothing on it may give rights on this computer
    options = ",".join((["ro"] if how == "ro" else ["rw"]) + ["nosuid", "nodev"] + mine + (["windows_names"] if kind == "ntfs3" and how != "ro" else []))
    for m in p["mounts"]:
        try: run("umount", m)
        except Stop as e: raise reason(str(e))
    Path(at).mkdir(parents=True, exist_ok=True)
    try: run("mount", "-t", kind, "-o", options, dev, at)
    except Stop as e:
        try: os.rmdir(at)
        except OSError: pass
        raise reason(str(e), p["fs"])
    if not re.fullmatch(r"[A-Za-z0-9-]{4,64}", p["uuid"]): raise Stop("This one can not be kept")
    out += [f"{MARK}{p['label'] or at.split('/')[-1]}", f"UUID={p['uuid']} {at} {kind} {options},nofail,x-systemd.device-timeout=10s 0 0"]
    try: write_fstab(before, out)
    except (Stop, OSError):
        subprocess.run(["umount", at], capture_output=True); raise
    return at


def write_fstab(before, lines):
    keep = Path(os.environ.get("ARARYA_KEEP") or "/var/backups/ararya-disks"); keep.mkdir(parents=True, exist_ok=True, mode=0o700)
    (keep / f"fstab-{time.strftime('%Y%m%d-%H%M%S')}").write_text(before)
    to = os.path.realpath(FSTAB); new = to + ".ararya"
    with open(new, "w") as f: f.write("\n".join(lines) + "\n"); f.flush(); os.fsync(f.fileno())
    os.chmod(new, 0o644)
    fine = lambda f: not shutil.which("findmnt") or subprocess.run(["findmnt", "--verify", "--tab-file", f], capture_output=True).returncode == 0
    if fine(FSTAB) and not fine(new): os.unlink(new); raise Stop("The new /etc/fstab would not be right, so the old one stays")
    os.replace(new, to); subprocess.run(["systemctl", "daemon-reload"], capture_output=True)


def one(a):
    what, dev = a[0], a[1]
    if what == "mount": return {"at": mount_now(dev, "ro" in a[2:])}
    if what == "unmount": unmount_now(dev); return {}
    if what == "unlock":
        part_of(dev); code, out = udisks("unlock", "-b", dev, "--key-file", "/dev/stdin", stdin=sys.stdin.readline().rstrip("\n")); m = re.search(r" as (/dev/\S+?)\.?$", out, re.M)
        if code or not m: raise reason(out)
        code, out = udisks("mount", "-b", m[1]); m = re.search(r" at (/.+?)\.?$", out, re.M)
        if code or not m: raise reason(out)
        return {"at": m[1]}
    if what == "always" and len(a) > 2 and a[2] in ("on", "ro", "off"):
        if os.geteuid(): raise Stop("Needs administrator rights")
        return {"at": always(dev, a[2])}
    raise Stop("Unknown step")


def say(**what):
    try: print(json.dumps(what), flush=True)
    except OSError: pass                # the window may be gone; finish anyway


def main():
    if sys.argv[1:] == ["list"]:
        got, well = snapshot(), health()
        for d in got["disks"]: d["health"] = well.get(d["serial"].strip()) if d["serial"] else None
        print(json.dumps(got)); return 0
    if len(sys.argv) > 2 and sys.argv[1] in ("mount", "unmount", "unlock", "always"):
        try: say(done=True, **one(sys.argv[1:])); return 0
        except (Stop, OSError, KeyError) as e: say(error=str(e), dirty=isinstance(e, Dirty)); return 1
    if len(sys.argv) != 3 or sys.argv[1] != "apply": print(__doc__, file=sys.stderr); return 2
    if os.geteuid() != 0: say(error="Needs administrator rights"); return 1
    for s in (signal.SIGTERM, signal.SIGHUP, signal.SIGINT, signal.SIGPIPE): signal.signal(s, signal.SIG_IGN)
    try:
        plan = json.loads(sys.argv[2])
        carry_out(plan, check(plan))
    except (Stop, KeyError, TypeError, ValueError, OSError) as e:
        say(error=str(e) if isinstance(e, Stop) else "Something unexpected happened", detail="" if isinstance(e, Stop) else f"{type(e).__name__}: {e}")
        return 1
    say(done=True)
    return 0


sys.exit(main())
