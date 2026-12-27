"""What the assistant may look at: logs, the state of the computer, configuration files, the check-up."""
import json, os, re
from pathlib import Path
from . import cards
from .base import CONF, HERE, HOME, RUN, sh, tail, text

def hypr_log():
    his = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", ""); s = text(RUN.parent / "hypr" / his / "hyprland.log") if his else ""
    bad = [l for l in s.splitlines() if re.search(r"\b(ERR|WARN|CRIT|error|fail)", l)]
    return "Errors and warnings:\n" + "\n".join(bad[-60:]) + "\n\nLast lines:\n" + tail(s, 40) if s else "No log of Hyprland was found."

def logs(source, unit="", find="", minutes=0):
    since = ["--since", f"-{int(minutes)}min"] if minutes else ["-b"]
    if source == "hyprland": s = hypr_log()
    elif source == "shell": s = sh("qs", "log", "--tail", "400")
    elif source == "system": s = sh("journalctl", *since, "-p", "warning", "-n", "160", "--no-pager", "-o", "short", "--no-hostname")
    elif source == "user": s = sh("journalctl", "--user", *since, "-p", "warning", "-n", "160", "--no-pager", "-o", "short", "--no-hostname")
    elif source == "kernel": s = sh("journalctl", "-k", *since, "-p", "warning", "-n", "160", "--no-pager", "-o", "short", "--no-hostname")
    elif source == "previous_start": s = sh("journalctl", "-b", "-1", "-p", "warning", "-n", "160", "--no-pager", "-o", "short", "--no-hostname")
    elif source == "crashes": s = sh("coredumpctl", "list", "-r", "-n", "15", "--no-pager")
    elif source == "packages": s = tail(text("/var/log/pacman.log"), 120)
    elif source == "unit":
        if not re.fullmatch(r"[\w@.:\\-]+", unit) or unit.startswith("-"): return "Give the name of a unit, for example pipewire.service."
        s = "\n\n".join(sh("systemctl", *u, "status", "-n", "0", "--no-pager", unit) + "\n" + sh("journalctl", *u, *since, "-u", unit, "-n", "120", "--no-pager", "-o", "short", "--no-hostname") for u in ([], ["--user"]))
    else: return "There is no such log."
    if find: s = "\n".join(l for l in s.splitlines() if find.lower() in l.lower()) or f"No line has {find!r} in it."
    return s

def drop_titles(s): return re.sub(r"(?im)^\s*(title|initialTitle):.*$", "", s)
AREAS = {
    "monitors": lambda: sh("hyprctl", "monitors", "all"), "hyprland_errors": lambda: sh("hyprctl", "configerrors") + "\n" + sh("hyprctl", "version"),
    "input": lambda: sh("hyprctl", "devices"), "shortcuts": lambda: "\n".join(re.findall(r"(?m)^\s*(?:modmask|key|description|dispatcher|arg): .*$", sh("hyprctl", "binds"))),
    "windows": lambda: re.sub(r"(?m)^Window (\w+) -> .*$", r"Window \1", drop_titles(sh("hyprctl", "clients"))),
    "sound": lambda: sh("wpctl", "status") + "\n" + sh("systemctl", "--user", "--no-pager", "is-active", "pipewire", "wireplumber", "pipewire-pulse"),
    "network": lambda: sh("nmcli", "-f", "DEVICE,TYPE,STATE", "device") + "\n" + sh("nmcli", "general") + "\n" + sh("rfkill") + "\n" + sh("resolvectl", "status", "--no-pager"),
    "bluetooth": lambda: sh("bluetoothctl", "show", t=4) + "\n" + sh("systemctl", "is-active", "bluetooth"),
    "portals": lambda: sh("systemctl", "--user", "--no-pager", "-n", "15", "status", "xdg-desktop-portal", "xdg-desktop-portal-hyprland", "xdg-desktop-portal-gtk") + "\n" + "\n".join(text(p) for p in CONF.glob("xdg-desktop-portal/*.conf")),
    "graphics": lambda: sh("lspci", "-k", "-d", "::03xx") + "\n" + sh("nvidia-smi", "--query-gpu=name,driver_version,pstate,memory.used,memory.total", "--format=csv") + "\n" + text("/proc/cmdline") + "\n" + sh("sh", "-c", "env | grep -E '^(NVIDIA|__|LIBVA|GBM|AQ_|WLR|VK_|QT_|GDK|XDG_CURRENT|XDG_SESSION_TYPE|ELECTRON|MOZ)'"),
    "power": lambda: "\n".join(f"{f.parent.name}/{f.name}: {text(f).strip()}" for f in Path("/sys/class/power_supply").glob("*/*") if f.name in ("status", "capacity", "cycle_count", "energy_full", "energy_full_design", "charge_control_end_threshold", "online", "type")) + "\nsleep: " + text("/sys/power/mem_sleep") + sh("systemd-inhibit", "--list", "--no-pager"),
    "disk": lambda: sh("df", "-hT", "-x", "tmpfs", "-x", "devtmpfs", "-x", "efivarfs") + "\n" + sh("lsblk", "-o", "NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS,RO"),
    "services": lambda: "System:\n" + sh("systemctl", "--failed", "--no-pager") + "\n\nUser:\n" + sh("systemctl", "--user", "--failed", "--no-pager"),
    "processes": lambda: sh("sh", "-c", "ps -eo pid,pcpu,pmem,etimes,comm --sort=-pcpu | head -16; ps -eo pid,pcpu,pmem,etimes,comm --sort=-pmem | head -12"),
    "summary": lambda: "\n".join([sh("uname", "-r"), sh("uptime", "-p"), sh("sh", "-c", "grep -m1 'model name' /proc/cpuinfo; free -h; . /etc/os-release; echo $PRETTY_NAME"), "Ararya Shell " + text(HERE.parent / "VERSION").strip(), sh("sh", "-c", "pacman -Q hyprland quickshell quickshell-git qt6-base linux mesa nvidia-utils pipewire xdg-desktop-portal-hyprland 2>/dev/null"), text("/sys/devices/virtual/dmi/id/product_name").strip()]),
}
def look(area): return AREAS[area]() if area in AREAS else "There is no such area."

FOLDERS = ["hypr", "quickshell", "kitty", "xdg-desktop-portal", "gtk-3.0", "gtk-4.0", "qt6ct", "qt5ct", "matugen", "fastfetch", "environment.d", "uwsm", "pipewire", "wireplumber", "systemd/user"]
SYSTEM = ["/etc/pacman.conf", "/etc/mkinitcpio.conf", "/etc/modprobe.d", "/etc/modules-load.d", "/etc/environment", "/etc/sddm.conf", "/etc/sddm.conf.d", "/etc/X11/xorg.conf.d", "/etc/systemd/logind.conf", "/etc/systemd/logind.conf.d", "/etc/systemd/sleep.conf", "/etc/systemd/sleep.conf.d", "/etc/default/grub", "/etc/NetworkManager/NetworkManager.conf", "/etc/NetworkManager/conf.d", "/boot/loader/loader.conf"]

def allowed(path):
    p = Path(path.replace("~", str(HOME), 1) if path.startswith("~") else path)
    p = (p if p.is_absolute() else CONF / p).resolve()
    roots = [(CONF / f).resolve() for f in FOLDERS] + [Path(f) for f in SYSTEM]
    if not any(p == r or r in p.parents for r in roots) or re.search(r"(?i)secret|credential|cookie|token|password|\.key$|\.pem$|/\.git/", str(p)): return None
    return p

def read_config(path, find="", start=1):
    p = allowed(path)
    if p is None: return "This file may not be read. Folders that may: " + ", ".join("~/.config/" + f for f in FOLDERS) + ", " + ", ".join(SYSTEM)
    try:
        if p.is_dir(): return "\n".join(sorted(f"{f.name}{'/' if f.is_dir() else ''}" for f in p.iterdir())[:200])
        if p.stat().st_size > 400_000 or b"\0" in p.open("rb").read(2000): return "This is not a text file, or too big."
        rows = [f"{i}: {l}" for i, l in enumerate(p.read_text(errors="replace").splitlines(), 1)]
    except OSError as e: return f"Could not be read: {e.strerror}"
    if find:
        hits = [i for i, l in enumerate(rows) if find.lower() in l.lower()][:30]; keep = sorted({k for i in hits for k in range(max(0, i - 3), min(len(rows), i + 4))}); return "\n".join(rows[k] for k in keep) or "Not in there."
    return "\n".join(rows[max(0, int(start) - 1):][:260])

def check_up():
    rows = []
    for l in sh("python3", "-I", str(HERE / "checkup.py"), "look", t=60).splitlines():
        try: r = json.loads(l)
        except ValueError: continue
        if r.get("id"): rows.append(r)
    cards.CARDS.update({r["id"]: r for r in rows})
    return "\n".join(f"[{'fine' if r['ok'] else 'WRONG' if r['ok'] is False else 'note'}] {r['name']}: {r['note']}" + (f" (repair id: {r['id']}, button \"{r['fix']}\")" if r["fix"] and not r["install"] else f" (package missing: {r['install']})" if r["install"] else "") for r in rows)

def packages(find):
    if not re.fullmatch(r"[\w@.+-]+", find) or find.startswith("-"): return "Give a part of a package's name."
    return tail(sh("sh", "-c", 'pacman -Q | grep -i -- "$1"', "sh", find), 60) or "Nothing installed has that name."
