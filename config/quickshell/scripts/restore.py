#!/usr/bin/env python3
"""Snapshots of the system for Ararya Restore (btrfs only). Personal files in /home are never part of it.
  restore.py list                      what there is (JSON, needs no rights)
  restore.py on | off                  a snapshot before every update, through a pacman hook (root)
  restore.py make NOTE | delete ID     (root)
  restore.py restore ID                go back to a snapshot at the next start (root)
Snapshots live next to the root subvolume, in @ararya-snapshots. Kernels on a separate /boot are kept with them,
because an old system does not start with a newer kernel."""
import contextlib, fcntl, filecmp, json, os, re, shutil, subprocess, sys, tempfile, time
from pathlib import Path

INDEX, STORE, KEEP = Path("/var/lib/ararya/restore.json"), "@ararya-snapshots", {"auto": 8, "before": 3}
HOOK, HOME = Path("/etc/pacman.d/hooks/10-ararya-snapshot.hook"), Path("/usr/local/lib/ararya/restore.py")
BOOT = ("vmlinuz*", "initramfs-*", "*-ucode.img", "EFI/Linux/*.efi")
HOOK_TEXT = f"""# Written by Ararya Restore
[Trigger]
Operation = Upgrade
Operation = Remove
Type = Package
Target = *
[Action]
Description = Taking a snapshot to go back to...
When = PreTransaction
Exec = /usr/bin/python3 -I {HOME} auto
"""


class Stop(Exception): pass


def run(*cmd):
    r = subprocess.run(cmd, capture_output=True, text=True, env={"PATH": "/usr/bin:/usr/sbin:/bin", "LC_ALL": "C"})
    if r.returncode: raise Stop(f"{cmd[0]}: {((r.stderr or r.stdout).strip().splitlines() or ['failed'])[-1]}")
    return r.stdout.strip()


def root():
    """device, name of the root subvolume, or why this computer can not do it"""
    # the snapshots are taken by a hook of pacman, and what starts an older system again was only ever made for Arch
    if not Path("/etc/pacman.conf").exists():
        if Path("/etc/NIXOS").exists() or Path("/run/current-system/profile").exists(): raise Stop("This system keeps its earlier versions by itself. Choose one in the menu when the computer starts")
        raise Stop("Going back to a snapshot works only on Arch and its relatives. Here, Timeshift or Snapper do the same")
    kind, source, sub = (run("findmnt", "-nro", k, "/") for k in ("FSTYPE", "SOURCE", "FSROOT"))
    if kind != "btrfs": raise Stop("Snapshots need btrfs as the file system of the system")
    if not re.fullmatch(r"/[^/]+", sub): raise Stop("The system has to be in a btrfs subvolume of its own, such as @")
    if "subvolid=" in Path("/proc/cmdline").read_text(): raise Stop("The boot entry names a subvolume by number. Use rootflags=subvol= instead")
    if not shutil.which("btrfs"): raise Stop("The package btrfs-progs is missing")
    return source.split("[")[0], sub[1:]


@contextlib.contextmanager
def top():
    dev, sub = root()
    with open("/run/ararya-restore.lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        at = Path(tempfile.mkdtemp(prefix="ararya-", dir="/run"))
        try:
            run("mount", "-t", "btrfs", "-o", "subvolid=5", dev, str(at))
            try:
                (at / STORE).mkdir(mode=0o700, exist_ok=True)
                yield at, sub
                index(at)
            finally: run("umount", str(at))
        finally: at.rmdir()


def infos(at):
    out = []
    for d in (at / STORE).iterdir():
        try: out.append(json.loads((d / "info.json").read_text()))
        except (OSError, ValueError): pass
    return sorted(out, key=lambda i: i["id"], reverse=True)


def index(at, base=Path("/"), **more):
    f = base / INDEX.relative_to("/")
    f.parent.mkdir(parents=True, exist_ok=True)
    t = f.with_suffix(".new"); t.write_text(json.dumps({"items": infos(at), **more})); t.chmod(0o644); t.replace(f)


def apart(): return subprocess.run(["mountpoint", "-q", "/boot"]).returncode == 0
def boot_files(d): return [f.relative_to(d) for g in BOOT for f in d.glob(g) if f.is_file()]


def make(at, kind, note):
    """snapshot of the running system"""
    for old in at.glob("*.ararya-old-*"):                       # left by an earlier restore, no longer running
        if old.name != root()[1]: subprocess.run(["btrfs", "subvolume", "delete", str(old)], capture_output=True)
    now = time.strftime("%Y%m%d-%H%M%S")
    d = at / STORE / now
    d.mkdir()
    try:
        run("btrfs", "subvolume", "snapshot", "-r", "/", str(d / "root"))
        if apart():
            last = [at / STORE / i["id"] / "boot" for i in infos(at)]
            for f in boot_files(Path("/boot")):
                to = d / "boot" / f
                to.parent.mkdir(parents=True, exist_ok=True)
                same = next((l / f for l in last if (l / f).exists() and filecmp.cmp(l / f, Path("/boot") / f, False)), None)
                if same: os.link(same, to)                      # the same kernel is stored once
                else: shutil.copyfile(Path("/boot") / f, to)
        (d / "info.json").write_text(json.dumps({"id": now, "time": int(time.time()), "kind": kind, "note": note[:80], "kernel": os.uname().release}))
    except BaseException:
        remove(at, now); raise
    for k, n in KEEP.items():
        for i in [i for i in infos(at) if i["kind"] == k][n:]: remove(at, i["id"])
    return now


def remove(at, one):
    if not re.fullmatch(r"\d{8}-\d{6}", one): raise Stop("No such snapshot")
    d = at / STORE / one
    if not d.is_dir(): raise Stop("No such snapshot")
    if (d / "root").exists(): run("btrfs", "subvolume", "delete", str(d / "root"))
    shutil.rmtree(d)


def nested(at, sub):
    """subvolumes inside the root one, such as /var/lib/machines; snapshots leave them out"""
    lines = run("btrfs", "subvolume", "list", str(at)).splitlines()
    return [p.split("/", 1)[1] for p in (l.split(" path ", 1)[1] for l in lines) if p.startswith(sub + "/")]


def restore(at, sub, one):
    if not re.fullmatch(r"\d{8}-\d{6}", one) or not (at / STORE / one / "root").is_dir(): raise Stop("No such snapshot")
    if Path("/var/lib/pacman/db.lck").exists(): raise Stop("Packages are being installed right now. Try again after that")
    # a running system keeps following its subvolume, also after it was renamed
    if Path("/run/ararya-restored").exists() or ".ararya-old-" in sub: raise Stop("Already going back at the next start. Restart first")
    src, info = at / STORE / one, json.loads((at / STORE / one / "info.json").read_text())
    make(at, "before", "Before going back to " + time.strftime("%-d %b, %H:%M", time.localtime(info["time"])))
    new, old = at / f"{sub}.ararya-new", at / f"{sub}.ararya-old-{one}-{int(time.time())}"
    if new.exists(): run("btrfs", "subvolume", "delete", str(new))
    run("btrfs", "subvolume", "snapshot", str(src / "root"), str(new))
    fresh = []
    try:
        (new / "var/lib/pacman/db.lck").unlink(missing_ok=True)      # the hook runs while pacman holds it
        tab = new / "etc/fstab"
        if tab.exists(): tab.write_text(re.sub(r"(?m)^(\s*[^#\s]\S*\s+/\s+.*?),?subvolid=\d+", r"\1", tab.read_text()))
        index(at, new, went=int(time.time()), to=info["time"])
        if apart() and (src / "boot").exists():                      # everything is on the disk before anything is swapped
            files = [f for f in boot_files(src / "boot") if not (Path("/boot") / f).exists() or not filecmp.cmp(src / "boot" / f, Path("/boot") / f, False)]
            if sum((src / "boot" / f).stat().st_size for f in files) > shutil.disk_usage("/boot").free - 2_000_000: raise Stop("There is not enough free space in /boot")
            for f in files:
                to = Path("/boot") / f
                part = to.with_name(to.name + ".ararya-new")
                to.parent.mkdir(parents=True, exist_ok=True); fresh.append((part, to))
                shutil.copyfile(src / "boot" / f, part)
                if not filecmp.cmp(src / "boot" / f, part, False): raise Stop("Writing to /boot failed")
        os.sync()
        inner = nested(at, sub)
        (at / sub).rename(old)
        try: new.rename(at / sub)
        except OSError: old.rename(at / sub); raise
    except BaseException:
        for part, _ in fresh: part.unlink(missing_ok=True)
        if new.exists(): run("btrfs", "subvolume", "delete", str(new))
        raise
    for part, to in fresh: part.replace(to)
    for p in inner:
        with contextlib.suppress(OSError):
            if (at / sub / p).is_dir(): (at / sub / p).rmdir()
            (old / p).rename(at / sub / p)
    if "subvol=" not in Path("/proc/cmdline").read_text(): run("btrfs", "subvolume", "set-default", str(at / sub))
    os.sync()


def main():
    what, arg = (sys.argv[1:] or [""])[0], (sys.argv[2:] or [""])[0]
    if what == "list":
        out = {"items": [], "on": HOOK.exists(), "why": "", "went": 0, "to": 0, "old": False}
        with contextlib.suppress(OSError): out["old"] = HOOK.exists() and HOME.read_text() != Path(__file__).read_text()
        try: root()
        except Stop as e: out["why"] = str(e)
        with contextlib.suppress(OSError, ValueError): out.update(json.loads(INDEX.read_text()))
        # once restarted, the restored system carries its own index; until then the note belongs to the old one
        out["pending"] = Path("/run/ararya-restored").exists()
        return print(json.dumps(out))
    if os.geteuid(): raise Stop("This needs administrator rights")
    os.umask(0o022)
    if what == "on":
        root()
        HOME.parent.mkdir(parents=True, exist_ok=True); HOOK.parent.mkdir(parents=True, exist_ok=True)
        HOME.write_text(Path(__file__).read_text()); HOME.chmod(0o755); HOOK.write_text(HOOK_TEXT)
        with top() as (at, _): infos(at) or make(at, "manual", "First snapshot")
    elif what == "off":
        HOOK.unlink(missing_ok=True); HOME.unlink(missing_ok=True)
    elif what == "auto":
        if Path("/run/ararya-restored").exists(): return              # already on the way back
        with top() as (at, _): make(at, "auto", "Before an update")
    elif what == "make":
        with top() as (at, _): make(at, "manual", arg or "Made by hand")
    elif what == "delete":
        with top() as (at, _): remove(at, arg)
    elif what == "restore":
        with top() as (at, sub): restore(at, sub, arg)
        Path("/run/ararya-restored").touch()
    else: raise Stop("Unknown command")
    print(json.dumps({"done": True}))


try: main()
except (Stop, OSError) as e:
    print(json.dumps({"error": str(e)})); sys.exit(1)
