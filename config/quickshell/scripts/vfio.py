"""Set a graphics card aside for virtual machines, or give it back. Runs as root through pkexec.
  vfio.py on 0000:01:00.0 | off
Only writes four small files. They count from the next start; ararya_nogpu on the kernel command line skips them once.
"""
import json, os, pwd, re, subprocess, sys
from pathlib import Path

RULES = Path("/etc/udev/rules.d/05-ararya-vfio.rules")
LIMIT = Path("/etc/security/limits.d/90-ararya-vfio.conf")
LOAD = Path("/etc/modules-load.d/ararya-vfio.conf")
SYS = Path("/sys/bus/pci/devices")


class Stop(Exception): pass


def early(driver):
    """Is the driver in the start-up image? Then it takes the card before any rule is read."""
    if not driver: return False
    for img in Path("/boot").glob("initramfs-*.img"):
        if "fallback" in img.name: continue
        out = subprocess.run(["lsinitcpio", str(img)], capture_output=True, text=True).stdout
        if re.search(rf"/{re.escape(driver)}\.ko", out): return True
    return False


def on(at):
    if not re.fullmatch(r"[0-9a-f]{4}:[0-9a-f]{2}:[0-9a-f]{2}\.[0-7]", at) or not (SYS / at).is_dir(): raise Stop("No such card")
    d = SYS / at
    if not (d / "class").read_text().startswith("0x03"): raise Stop("That is not a graphics card")
    others = [x for x in SYS.iterdir() if x.name != at and (x / "class").read_text().startswith("0x03")]
    if not others: raise Stop("Linux needs its only graphics card itself")
    for c in (d / "drm").glob("card*/card*-*"):
        if re.search(r"eDP|LVDS|DSI", c.name) and (c / "status").read_text().strip() == "connected": raise Stop("The built-in screen runs on this card")
    group = (d / "iommu_group").resolve()
    if not group.name.isdigit(): raise Stop("IOMMU is off")
    parts = [p.name for p in sorted((group / "devices").iterdir()) if not (p / "class").read_text().startswith("0x0604")]
    if any(p[:-1] != at[:-1] for p in parts): raise Stop("The card shares its group with other hardware")
    if early((d / "driver").resolve().name if (d / "driver").exists() else ""): raise Stop("The start-up image loads the driver of this card already. Take it out of MODULES in /etc/mkinitcpio.conf first")
    user = pwd.getpwuid(int(os.environ["PKEXEC_UID"])).pw_name
    kb = int(re.search(r"MemTotal:\s+(\d+)", Path("/proc/meminfo").read_text())[1])
    lines = ["# Written by Ararya Emulator. Remove this file to give the card back to Linux.",
        'ACTION=="remove", GOTO="ararya_end"', 'IMPORT{cmdline}="ararya_nogpu"', 'ENV{ararya_nogpu}=="1", GOTO="ararya_end"']
    lines += [f'SUBSYSTEM=="pci", KERNEL=="{p}", ATTR{{driver_override}}="vfio-pci", RUN+="/usr/bin/modprobe vfio-pci", RUN+="/bin/sh -c \'echo {p} > /sys/bus/pci/drivers_probe\'"' for p in parts]
    lines += [f'SUBSYSTEM=="vfio", KERNEL=="{group.name}", OWNER="{user}", MODE="0600", TAG+="uaccess"', 'LABEL="ararya_end"', ""]
    for f, body in ((LOAD, "vfio-pci\n"), (LIMIT, f"# Written by Ararya Emulator: a machine with a real card keeps its memory in place\n{user} - memlock {kb}\n"), (RULES, "\n".join(lines))):
        f.parent.mkdir(parents=True, exist_ok=True); f.write_text(body); f.chmod(0o644)
    subprocess.run(["udevadm", "control", "--reload"], capture_output=True)


def main():
    what = sys.argv[1]
    if os.geteuid(): raise Stop("This needs administrator rights")
    if what == "on": on(sys.argv[2])
    elif what == "off":
        for f in (RULES, LIMIT, LOAD): f.unlink(missing_ok=True)
        subprocess.run(["udevadm", "control", "--reload"], capture_output=True)
    else: raise Stop("Unknown command")
    print(json.dumps({"done": True}))


try: main()
except (Stop, OSError, KeyError, IndexError) as e:
    print(json.dumps({"error": str(e)})); sys.exit(1)
