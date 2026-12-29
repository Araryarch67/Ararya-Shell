#!/usr/bin/env python3
"""What usually goes wrong on Hyprland and Arch, looked for on this computer. For Ararya Shell Settings > Check-up.
  checkup.py look        one JSON line per check
  checkup.py fix ID      repairs one of them; asks for the password with pkexec where the system is changed
  checkup.py needs       packages this computer lacks, for the installer
  checkup.py care        what "ready" would turn on, one per line
  checkup.py ready       turns on what a new installation still lacks: login screen, clock, Bluetooth, power modes, memory, SSD care, folders
  checkup.py report      the checks as text, for the installer
Nothing is changed by looking, and "fix" only ever does what its button says."""
import datetime, json, os, re, resource, shutil, subprocess, sys, time
from pathlib import Path

HOME, CONF = Path.home(), Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
REL = os.uname().release
CHECKS, FIXES = [], {}


def run(*a, t=12, **k):
    try: r = subprocess.run(a, capture_output=True, text=True, errors="replace", timeout=t, stdin=subprocess.DEVNULL, **k); return r.returncode, r.stdout
    except (OSError, subprocess.TimeoutExpired): return 127, ""
def read(p):
    try: return Path(p).read_text(errors="replace")
    except OSError: return ""
def has(c): return shutil.which(c) is not None
_pk = None
def pkg(n):
    global _pk
    if _pk is None: _pk = {l.split(" ")[0] for l in run("pacman", "-Q")[1].splitlines()}
    return n in _pk
def user(unit): return run("systemctl", "--user", "is-active", unit)[1].strip() == "active"
def system(unit, what="is-active"): return run("systemctl", what, unit)[1].strip()
SYSTEMD = Path("/run/systemd/system").is_dir()
def comms(uid=None):
    """names of what runs; the kernel keeps 15 letters, and Nix calls a program .name-wrapped"""
    for p in Path("/proc").iterdir():
        if not p.name.isdigit(): continue
        try:
            if uid is None or p.stat().st_uid == uid: yield read(p / "comm").strip()
        except OSError: pass
def running(*names):
    all_ = set(comms(os.getuid()))
    return sorted({n for n in names if {n[:15], f".{n}-wrapped"[:15]} & all_})
def daemon(name, *also): return system(name) == "active" if SYSTEMD else bool({n[:15] for n in (name, *also)} & set(comms()))
# in a terminal and in the installer sudo asks, with a window pkexec
def root(script, *a): return subprocess.run([*(os.environ.get("ARARYA_ROOT") or "pkexec").split(), "bash", "-c", "PATH=$PATH:/usr/sbin:/sbin:/usr/local/lib/ararya/services\n" + script, "ararya", *a], stdin=subprocess.DEVNULL, capture_output=True, text=True)
def limit(who):
    m = re.search(r"Max realtime timeout\s+\S+\s+(\S+)", read(f"/proc/{who}/limits")); return m[1] if m else ""
def shells(): return [p.name for p in Path("/proc").iterdir() if p.name.isdigit() and read(p / "comm").strip() in ("qs", "quickshell", ".quickshell-wra") and os.path.exists(p) and p.stat().st_uid == os.getuid()]
def chassis(): return run("hostnamectl", "chassis")[1].strip() in ("laptop", "convertible", "tablet") or bool(list(Path("/sys/class/power_supply").glob("BAT*")))


def check(group, name):
    def d(f): CHECKS.append((f.__name__, group, name, f)); return f
    return d
def fix(word, ident=None):
    def d(f): FIXES[ident or f.__name__[4:]] = (word, f); return f
    return d
# a check returns (ok, note) or (ok, note, install) with ok True, False, or None for "good to know"


@check("Desktop", "Screen sharing and file dialogs")
def portal():
    if not pkg("xdg-desktop-portal-hyprland"): return False, "Sharing your screen needs a package", "xdg-desktop-portal-hyprland"
    # it starts when the first app asks for it
    if not user("xdg-desktop-portal") and run("busctl", "--user", "status", "org.freedesktop.portal.Desktop")[0] and run("dbus-send", "--session", "--print-reply", "--reply-timeout=8000", "--dest=org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus.StartServiceByName", "string:org.freedesktop.portal.Desktop", "uint32:0")[0]:
        return False, "The portal is not running, so sharing and file dialogs fail"
    if not SYSTEMD: return True, "Works"
    env = run("systemctl", "--user", "show-environment")[1]
    if "WAYLAND_DISPLAY=" not in env or "XDG_CURRENT_DESKTOP=Hyprland" not in env: return False, "Background services do not know which desktop runs"
    return True, "Works"
@fix("Restart it")
def fix_portal():
    subprocess.run(["dbus-update-activation-environment", "--systemd", "WAYLAND_DISPLAY", "XDG_CURRENT_DESKTOP", "HYPRLAND_INSTANCE_SIGNATURE", "PATH"])
    return subprocess.run(["systemctl", "--user", "restart", "xdg-desktop-portal-hyprland", "xdg-desktop-portal"]).returncode == 0

@check("Desktop", "Only one portal for screens")
def portals():
    bad = [p for p in ("xdg-desktop-portal-wlr", "xdg-desktop-portal-gnome") if pkg(p)]
    return (True, "No other one is in the way") if not bad else (None, ", ".join(bad) + " can take over screen sharing. Remove it when no other desktop needs it")

@check("Desktop", "Password questions")
def polkit():
    on = running("hyprpolkitagent", "polkit-gnome-au", "polkit-kde-auth", "polkit-mate-aut", "lxqt-policykit-", "quickshell", "qs", ".quickshell-wra")
    return (True, "Answered by " + ("the shell" if {"qs", "quickshell", ".quickshell-wra"} & set(on) else on[0])) if on else (False, "Nothing asks for passwords, so apps that need one fail quietly")

@check("Desktop", "Notifications")
def notes():
    code, out = run("busctl", "--user", "--json=short", "call", "org.freedesktop.Notifications", "/org/freedesktop/Notifications", "org.freedesktop.Notifications", "GetServerInformation")
    m = re.findall(r'"([^"]*)"', out)
    name = m[m.index("data") + 1] if "data" in m else ""
    other = running("mako", "dunst", "swaync", "fnott", "deadd-notificat")
    if other and "quickshell" not in name.lower(): return False, f"{', '.join(other)} takes them, so the shell shows none"
    return (True, "Shown by the shell") if name else (False, "Nobody shows them")
@fix("Stop the other")
def fix_notes():
    for n in ("mako", "dunst", "swaync", "fnott"):
        subprocess.run(["systemctl", "--user", "disable", "--now", n], capture_output=True); subprocess.run(["pkill", "-u", str(os.getuid()), "-x", n])
    return subprocess.run(["bash", str(Path(__file__).with_name("restart.sh"))]).returncode == 0

@check("Desktop", "Other bars and wallpapers")
def doubles():
    on = running("waybar", "eww", "ags", "ironbar", "hyprpanel", "hyprpaper", "swww-daemon", "awww-daemon", "swaybg", "mpvpaper", "wpaperd")
    return (True, "Nothing else draws the desktop") if not on else (None, ", ".join(on) + " also runs. Take it out of the autostart if you see two bars or the wrong picture")

@check("Desktop", "Locks by itself")
def idle():
    if not has("hypridle"): return False, "The package hypridle is missing", "hypridle"
    return (True, "hypridle is running") if running("hypridle") else (False, "hypridle is not running, so the screen never locks")
@fix("Start it")
def fix_idle():
    f = CONF / "hypr/idle-data.conf"
    if not f.exists(): f.write_text("")
    subprocess.Popen(["setsid", "-f", "hypridle"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); return True

@check("Desktop", "Hyprland and its parts fit together")
def fits():
    code, out = run("hyprctl", "version", "-j")
    try: v = json.loads(out).get("version") or json.loads(out).get("tag", "").lstrip("v")
    except ValueError: return None, "Hyprland gave no answer"
    p = re.search(r"^hyprland\S* (\d[\d.]*)", run("pacman", "-Q", "hyprland")[1], re.M)
    return (True, "Version " + v) if not p or "." not in p[1] or v.startswith(p[1]) else (False, f"{v} runs, {p[1]} is installed. Log out and in again")

@check("Desktop", "Settings files")
def configs():
    if (CONF / "hypr/hyprland.conf").exists() and (CONF / "hypr/hyprland.lua").exists(): return None, "hyprland.conf is also there. The Lua file is used, the other does nothing"
    if not inside(): return True, "One Hyprland config"
    bad = run("hyprctl", "configerrors")[1].strip()
    return (True, "No mistakes") if not bad or bad == "no errors" else (False, bad.split("\n")[0][:140])

@check("Desktop", "Saved passwords")
def keyring():
    if not (pkg("gnome-keyring") or pkg("kwallet")): return None, "Apps such as browsers and VS Code forget logins without a keyring", "gnome-keyring"
    login = "".join(read(f) for f in ("/etc/pam.d/sddm", "/etc/pam.d/login", "/etc/pam.d/greetd", "/etc/pam.d/system-login", "/etc/pam.d/lightdm", "/etc/pam.d/gdm-password", "/etc/pam.d/ly", "/etc/pam.d/plasmalogin"))
    return (True, "Opened when you log in") if re.search(r"pam_(gnome_keyring|kwallet5?)", login) else (None, "Installed, but it asks for its password separately")

@check("Desktop", "Mouse cursor")
def cursor():
    name = run("gsettings", "get", "org.gnome.desktop.interface", "cursor-theme")[1].strip().strip("'")
    dirs = [HOME / ".local/share/icons", HOME / ".icons", Path("/usr/share/icons")]
    there = lambda n: any((d / n / "cursors").is_dir() or (d / n / "hyprcursors").is_dir() for d in dirs)
    if there(name) or there("default"): return True, name or "default"
    return (None, f"{name or 'No theme'} is not installed, so some apps show another cursor", "" if any(there(p.name) for p in Path("/usr/share/icons").iterdir()) else "adwaita-cursors")

@check("Desktop", "Letters of other languages")
def letters():
    miss = [n for n, l in (("emoji", ":charset=1F600"), ("Chinese and Japanese", ":charset=4E2D"), ("Arabic", ":charset=0627")) if not run("fc-list", l, "family")[1].strip()]
    if not miss: return True, "Emoji and other scripts are there"
    return (False if "emoji" in miss else None), "Shown as empty boxes: " + ", ".join(miss), "noto-fonts" + (" noto-fonts-emoji" if "emoji" in miss else "") + (" noto-fonts-cjk" if "Chinese and Japanese" in miss else "")

@check("Desktop", "Your folders")
def folders():
    f = read(CONF / "user-dirs.dirs")
    d = [os.path.expandvars(x) for x in re.findall(r'^XDG_(?:DOWNLOAD|DOCUMENTS|PICTURES|VIDEOS|MUSIC)_DIR="(.*)"', f, re.M)]
    gone = [os.path.basename(x) for x in d if not os.path.isdir(x)]
    if not f: return False, "Downloads, Pictures and the others were never set up"
    return (True, "Downloads, Pictures and the others exist") if not gone else (False, "Missing: " + ", ".join(gone))
@fix("Create")
def fix_folders():
    if not (CONF / "user-dirs.dirs").exists() and has("xdg-user-dirs-update"): return subprocess.run(["xdg-user-dirs-update"]).returncode == 0
    for x in re.findall(r'^XDG_\w+_DIR="(.*)"', read(CONF / "user-dirs.dirs"), re.M): Path(os.path.expandvars(x)).mkdir(parents=True, exist_ok=True)
    return bool(read(CONF / "user-dirs.dirs"))


@check("Sleep", "Falls asleep")
def asleep():
    n = int(read("/sys/power/suspend_stats/fail").strip() or 0); who = read("/sys/power/suspend_stats/last_failed_dev").strip().split("\n")[0]
    if not list(Path("/sys/power").glob("state")) or "mem" not in read("/sys/power/state"): return None, "This computer cannot sleep"
    return (True, {"s2idle": "Light sleep (s2idle)", "deep": "Deep sleep (S3)"}.get((re.search(r"\[(\w+)\]", read("/sys/power/mem_sleep")) or ["", ""])[1], "Ready")) if not n else (None, f"Failed {n} {'time' if n == 1 else 'times'} since the start" + (f", stopped by {who}" if who else ""))

@check("Sleep", "Stays asleep")
def wakes():
    log = run("journalctl", "-k", "-b", "--no-pager", "-o", "short-unix", "-g", "PM: suspend (entry|exit)", t=20)[1]
    t, short, n = None, 0, 0
    for l in log.splitlines()[-40:]:
        m = re.match(r"([\d.]+)", l)
        if not m: continue
        if "entry" in l: t = float(m[1])
        elif t: n += 1; short += float(m[1]) - t < 12; t = None
    if os.path.exists("/etc/udev/rules.d/90-ararya-sleep.rules"): return True, "USB devices cannot wake it"
    if short >= 2: return False, f"Woke up again within seconds, {short} of {n} times. Often a mouse or a receiver does it"
    return True, "No early wake-ups" if n else "Not slept since the start"
@fix("Keep asleep")
def fix_wakes(): return root("""printf '%s\\n' '# Written by Ararya Shell: mice, keyboards and receivers do not wake the computer. Delete this file to undo' 'ACTION=="add", SUBSYSTEM=="usb", ATTR{power/wakeup}=="*", ATTR{power/wakeup}="disabled"' > /etc/udev/rules.d/90-ararya-sleep.rules
for f in /sys/bus/usb/devices/*/power/wakeup; do echo disabled > $f; done; exit 0""").returncode == 0

@check("Sleep", "Locked before it sleeps")
def locks():
    t = read(CONF / "hypr/hypridle.conf")
    return (True, "Nobody sees your windows when it wakes") if re.search(r"^\s*before_sleep_cmd\s*=.*lock", t, re.M) else (False, "hypridle.conf has no before_sleep_cmd that locks")

def nvidia(): return os.path.isdir("/sys/module/nvidia_drm")
@check("Graphics", "NVIDIA and the screens")
def modeset():
    if not nvidia(): return
    on = read("/sys/module/nvidia_drm/parameters/modeset").strip() == "Y"
    return on, "nvidia_drm.modeset is on" if on else "Screens on this card stay black without nvidia_drm.modeset"
@fix("Turn on")
def fix_modeset(): return root("echo 'options nvidia_drm modeset=1 fbdev=1' > /etc/modprobe.d/ararya-nvidia.conf && { ! command -v mkinitcpio >/dev/null || mkinitcpio -P; }").returncode == 0

@check("Graphics", "NVIDIA after sleep")
def nvsleep():
    if not nvidia(): return
    p = read("/proc/driver/nvidia/params")
    keeps, notif = bool(re.search(r"PreserveVideoMemoryAllocations: [12]", p)), "UseKernelSuspendNotifiers: 1" in p      # new drivers do it by themselves
    unit = system("nvidia-suspend.service", "is-enabled") == "enabled" and system("nvidia-resume.service", "is-enabled") == "enabled"
    if keeps and (unit or notif): return True, "Windows keep their picture"
    return False, "Windows can come back broken or black after sleeping"
@fix("Repair")
def fix_nvsleep(): return root("""set -e
echo 'options nvidia NVreg_PreserveVideoMemoryAllocations=1 NVreg_TemporaryFilePath=/var/tmp' > /etc/modprobe.d/ararya-nvidia-sleep.conf
systemctl enable nvidia-suspend.service nvidia-hibernate.service nvidia-resume.service
! command -v mkinitcpio >/dev/null || mkinitcpio -P""").returncode == 0

@check("Graphics", "Drawn by the graphics card")
def hardware():
    code, out = run("eglinfo", "-B")
    if code == 127: return None, "Install mesa-utils to test this", "mesa-utils"
    r = re.findall(r"(?:OpenGL core profile renderer|OpenGL renderer(?: string)?): (.+)", out)
    return (True, r[0].split("(")[0].strip()) if r and "llvmpipe" not in r[0] else (False, "The processor draws everything, which is slow and hot. See Drivers")

@check("Graphics", "X11 apps are sharp")
def x11():
    code, out = run("hyprctl", "getoption", "xwayland:force_zero_scaling", "-j")
    return (True, "They follow the scale of the screen") if re.search(r'(?:int|bool)"?: *(?:1|true)', out) else (False, "They are blurry on scaled screens. Turn on xwayland:force_zero_scaling under Hyprland")


@check("Sound and Bluetooth", "Sound")
def sound():
    down = [u for u in ("pipewire", "wireplumber", "pipewire-pulse") if not (user(u) or running(u) or u == "pipewire-pulse" and re.search(r"Server Name:.*PipeWire", run("pactl", "info")[1]))]
    if down: return False, "Not running: " + ", ".join(down)
    s = run("wpctl", "status")[1].split("Video")[0]
    if "Dummy Output" in s: return False, "No sound card was found, only a dummy", "" if pkg("sof-firmware") else "sof-firmware"
    return True, "PipeWire is running"
@fix("Restart it")
def fix_sound():
    if not SYSTEMD:
        for u in ("pipewire", "wireplumber", "pipewire-pulse"):
            if not running(u): subprocess.Popen(["setsid", "-f", u], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(1)
        return True
    return subprocess.run(["systemctl", "--user", "restart", "pipewire", "pipewire-pulse", "wireplumber"]).returncode == 0

@check("Sound and Bluetooth", "Sound works in the background without glitches")
def rtkit(): return (True, "rtkit gives it priority") if pkg("rtkit") else (None, "Sound can crackle when the computer is busy", "rtkit")

# The portal asks rtkit once, when it starts. If rtkit came later, it goes on saying that a sound thread may use 0 microseconds, PipeWire
# passes that on, and the kernel kills every app with such a thread the moment it plays something, without any message
@check("Sound and Bluetooth", "Apps may play sound with priority")
def playing():
    if not pkg("rtkit"): return None
    said = run("busctl", "--user", "get-property", "org.freedesktop.portal.Desktop", "/org/freedesktop/portal/desktop", "org.freedesktop.portal.Realtime", "RTTimeUSecMax")[1].split()
    if said == ["x", "0"]: return False, "Video editors and games can close by themselves when they play sound"
    # what counts is the shell, since it opens the apps; whoever runs this may be older
    if "0" in [limit(p) for p in shells()] or not shells() and resource.getrlimit(resource.RLIMIT_RTTIME)[1] == 0: return False, "Apps opened from Ararya Shell can close by themselves when they play sound"
    return True, "They do not get stopped for it"
@fix("Repair")
def fix_playing():
    ok = subprocess.run(["systemctl", "--user", "restart", "xdg-desktop-portal"]).returncode == 0
    # the shell has the old limit, and so has everything it opens
    if ok: subprocess.run(["systemd-run", "--user", "--quiet", "--collect", "--on-active=2", "--timer-property=AccuracySec=100ms", "-E", "WAYLAND_DISPLAY=" + os.environ.get("WAYLAND_DISPLAY", ""), "-E", "HYPRLAND_INSTANCE_SIGNATURE=" + os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", ""), "bash", str(Path(__file__).resolve().parent / "restart.sh")])
    return ok

@check("Sound and Bluetooth", "Bluetooth")
def blue():
    if not list(Path("/sys/class/bluetooth").glob("hci*")): return
    if not pkg("bluez"): return False, "The package bluez is missing", "bluez bluez-utils"
    on = system("bluetooth"); en = system("bluetooth", "is-enabled") == "enabled"
    return (True, "Ready") if on == "active" and en else (False, "Its service does not start by itself" if on == "active" else "Its service is not running")
@fix("Turn on")
def fix_blue(): return root("systemctl enable --now bluetooth").returncode == 0


@check("Network", "One program manages the network")
def network():
    on = [u for u in ("NetworkManager", "systemd-networkd", "dhcpcd", "connman") if daemon(u, "connmand" if u == "connman" else u)]
    if "NetworkManager" not in on: return False, "NetworkManager is not running, so the Wi-Fi list stays empty"
    return (True, "NetworkManager") if len(on) == 1 else (False, " and ".join(on) + " work against each other, connections drop")
@fix("Repair")
def fix_network(): return root("""systemctl enable --now NetworkManager
for u in dhcpcd connman systemd-networkd; do systemctl is-active -q $u && systemctl disable --now $u; [ $u != systemd-networkd ] || systemctl disable --now systemd-networkd.socket 2>/dev/null; done
# a cable the other program had set up: NetworkManager only looks on until told, and then nobody renews the address
for _ in 1 2 3 4 5 6 7 8 9 10; do nmcli general >/dev/null 2>&1 && break; sleep 1; done
LC_ALL=C nmcli -t -f DEVICE,TYPE,STATE device 2>/dev/null | sed -n 's/:ethernet:connected.*$//p' | while read -r d; do
    # older ones call it connected as well, but know no name servers for it
    [ -n "$(nmcli -g IP4.DNS,IP6.DNS device show "$d" 2>/dev/null | tr -d '[:space:]')" ] || nmcli -w 30 device connect "$d" >/dev/null 2>&1; done; exit 0""").returncode == 0

# whatever shows a login screen, or starts Hyprland from the console, stays
GREETERS = ("display-manager", "sddm", "greetd", "gdm", "lightdm", "ly", "ly@tty1", "ly@tty2", "lemurs", "plasmalogin", "cosmic-greeter")
def by_hand():
    files = [HOME / n for n in (".bash_profile", ".bash_login", ".profile", ".zprofile", ".zlogin", ".bashrc", ".zshrc")] + [CONF / "fish/config.fish"]
    return any(re.search(r"^[^#\n]*\b(start-hyprland|Hyprland|hyprland\.desktop|uwsm start)\b", read(f), re.M) for f in files)
@check("System", "Login screen")
def login():
    if any(system(u, "is-enabled") in ("enabled", "alias") for u in GREETERS):
        # Fedora turns SDDM on by itself, but a system without a desktop still starts as text
        if system("sddm", "is-enabled") != "enabled" or by_hand() or run("systemctl", "get-default")[1].strip() != "multi-user.target": return True, "It opens when the computer starts"
        return None, "SDDM is on, but the computer starts as text and never opens it"
    if by_hand(): return True, "Hyprland starts from the console"
    note = "The computer starts with a console. There Hyprland starts with: " + ("ararya-session" if os.path.exists("/usr/local/bin/ararya-session") else "start-hyprland")
    return (None, note) if has("sddm") else (None, note, "sddm")
# only for the next start: now it would take the screen away from who is working on it
@fix("Turn on")
def fix_login():
    if not has("sddm") or root("systemctl enable sddm && systemctl set-default graphical.target").returncode: return False
    if subprocess.run(["python3", "-I", str(Path(__file__).with_name("qylock.py")), "first"], stdin=subprocess.DEVNULL, capture_output=True).returncode: print("   The login screen has its plain look for now. Themes are in Settings, Lock and login", flush=True)
    return True

@check("Network", "Clock")
def clock():
    on = run("timedatectl", "show", "-P", "NTP")[1].strip() == "yes" or not SYSTEMD and bool({"chronyd", "ntpd", "openntpd"} & set(comms()))
    return on, "Set from the internet" if on else "Not set by itself. Websites fail when it is wrong"
@fix("Turn on")
def fix_clock(): return (root("timedatectl set-ntp true") if os.environ.get("ARARYA_ROOT") else subprocess.run(["timedatectl", "set-ntp", "true"])).returncode == 0

@check("Network", "Wi-Fi channels of your country")
def country():
    if not list(Path("/sys/class/net").glob("*/wireless")): return
    if not pkg("wireless-regdb"): return None, "Some 5 and 6 GHz networks stay hidden without it", "wireless-regdb"
    return True, "wireless-regdb is there"



# what listens for others, and for whom
WIDE = {"0.0.0.0", "*", "[::]", "::"}
def doors():
    out = {}
    for l in run("ss", "-Hltnp")[1].splitlines():
        f = l.split()
        if len(f) < 4: continue
        at, _, port = f[3].rpartition(":"); who = re.search(r'\(\("([^"]+)"', l)
        if at.split("%")[0] in WIDE and port.isdigit(): out[int(port)] = {"kdeconnectd": "KDE Connect"}.get(who[1], who[1]) if who else {22: "ssh", 445: "shared folders", 139: "shared folders", 631: "printing", 5355: "names"}.get(int(port), f"port {port}")
    return out
def walled():
    if re.search(r"^ENABLED=yes", read("/etc/ufw/ufw.conf"), re.M) and pkg("ufw") and system("ufw") == "active": return "ufw"
    return next((n for n in ("firewalld", "nftables", "iptables") if system(n) == "active"), "")

@check("Safety", "Firewall")
def firewall():
    on = walled()
    if on: return True, f"{on} watches who may connect"
    d = sorted(set(doors().values())); what = f"Others in the same Wi-Fi can reach: {', '.join(d[:5])}" + (f" and {len(d) - 5} more" if len(d) > 5 else "") if d else "Nothing listens for others right now"
    return (None, what + ". A firewall closes what you did not open", "ufw") if not pkg("ufw") else (None, what + ". Your phone, shared folders and printers keep working when it is on")
@fix("Turn on")
def fix_firewall():
    d = doors(); let = ["5353/udp"]
    if pkg("kdeconnect"): let += ["1714:1764/tcp", "1714:1764/udp"]
    if 445 in d: let += ["445/tcp", "3702/udp", "5357/tcp"]
    if 22 in d: let.append("22/tcp")              # whoever works from afar stays in
    if "steam" in d.values(): let += ["27031:27036/udp", "27036:27037/tcp"]
    return root("""set -e
ufw default deny incoming; ufw default allow outgoing; ufw default allow routed
for i in lo virbr0 waydroid0; do ufw allow in on $i; done
for p in "$@"; do ufw allow "$p"; done
ufw --force enable; systemctl enable --now ufw""", *let).returncode == 0

@check("Safety", "Working from afar")
def ssh():
    if system("sshd") != "active" and system("sshd.socket") != "active": return True, "Nobody can log in over the network"
    text = "".join(read(p) for p in [*sorted(Path("/etc/ssh/sshd_config.d").glob("*.conf")), "/etc/ssh/sshd_config"]); m = re.search(r"^\s*PasswordAuthentication\s+(\w+)", text, re.M | re.I)
    return (True, "ssh is on, with keys only") if m and m[1].lower() == "no" else (None, "ssh is on and accepts your password. Others can try to guess it, so turn ssh off when you do not use it")
@fix("Turn ssh off")
def fix_ssh(): return root("systemctl disable --now sshd.service; systemctl disable --now sshd.socket 2>/dev/null; ! systemctl is-active -q sshd").returncode == 0

@check("Safety", "Security updates")
def fresh():
    m = re.findall(r"^\[(\d{4}-\d\d-\d\d)[^\]]*\] \[PACMAN\] starting full system upgrade", read("/var/log/pacman.log"), re.M)
    if not m: return
    days = (datetime.date.today() - datetime.date.fromisoformat(m[-1])).days
    return (True, "The last one was " + ("today" if days < 1 else "yesterday" if days == 1 else f"{days} days ago")) if days < 31 else (False if days > 90 else None, f"The last update was {days} days ago. Holes that are known since then are still open")
@fix("Open Updates")
def fix_fresh(): return subprocess.run(["qs", "ipc", "call", "hub", "open", "updates"], capture_output=True).returncode == 0

@check("Safety", "Copy of your files")
def copies():
    try: last = json.loads(read(CONF / "ararya/backup.json")).get("last", 0)
    except (ValueError, AttributeError): last = 0
    if not last: return None, "There is no backup. When this disk breaks, your files are gone"
    days = int((time.time() - last) / 86400)
    return (True, "Last backup " + ("today" if days < 1 else f"{days} {'day' if days == 1 else 'days'} ago")) if days < 31 else (None, f"The last backup is {days} days old")
@fix("Open Backup")
def fix_copies(): return subprocess.run(["qs", "ipc", "call", "hub", "open", "backup"], capture_output=True).returncode == 0


@check("System", "Kernel")
def kernel():
    ok = os.path.isdir(f"/usr/lib/modules/{REL}/kernel") or os.path.isdir(f"/lib/modules/{REL}/kernel") or any(os.path.isdir(f"/run/booted-system/{d}/lib/modules/{REL}") for d in ("kernel-modules", "kernel", "profile"))
    return ok, REL if ok else "It was updated. Until you restart, USB sticks and VPNs may not work"

@check("System", "Free space")
def space():
    low = []
    for m in dict.fromkeys(("/", "/home", "/boot", "/efi", "/boot/efi")):
        if not os.path.ismount(m): continue
        try: s = shutil.disk_usage(m)
        except OSError: continue
        if s.free < (60e6 if "boot" in m or "efi" in m else max(5e9, s.total * .04)): low.append(f"{m} has {s.free / 1e9:.1f} GB left")
    return (True, "Enough") if not low else (False, ", ".join(low))

@check("System", "Memory for heavy days")
def swap():
    on = len(read("/proc/swaps").strip().splitlines()) > 1
    ram = int(re.search(r"MemTotal:\s+(\d+)", read("/proc/meminfo"))[1]) / 1e6
    return (True, "zram" if "zram" in read("/proc/swaps") else "Swap is on") if on else (False if ram < 20 else None, "No swap. When memory is full, the computer freezes", "")
@fix("Add zram")
def fix_swap(): return root("""set -e
pacman -S --needed --noconfirm zram-generator
[ -e /etc/systemd/zram-generator.conf ] || printf '%s\\n' '# Written by Ararya Shell' '[zram0]' 'zram-size = min(ram / 2, 8192)' 'compression-algorithm = zstd' > /etc/systemd/zram-generator.conf
systemctl daemon-reload; systemctl start systemd-zram-setup@zram0""").returncode == 0

@check("System", "SSD care")
def trim():
    if not any(read(d / "queue/rotational").strip() == "0" and read(d / "queue/discard_max_bytes").strip() not in ("", "0") for d in Path("/sys/block").iterdir() if d.name.startswith(("sd", "nvme", "mmc"))): return
    on = system("fstrim.timer", "is-enabled") == "enabled" or "discard" in read("/proc/mounts")
    return (True, "Tidied every week") if on else (None, "It stays faster when it is tidied every week")
@fix("Turn on")
def fix_trim(): return root("systemctl enable --now fstrim.timer").returncode == 0

@check("System", "Broken services")
def failed():
    def broken(*who):
        l = [x.split()[0] for x in run("systemctl", *who, "--failed", "--plain", "--no-legend")[1].splitlines() if x.split()]
        # what a program started once with systemd-run is over, not broken
        return [u for u in l if run("systemctl", *who, "show", u, "-p", "Transient", "--value")[1].strip() != "yes"]
    l = broken() + broken("--user")
    # only the reserve: the shell asks for passwords itself
    if running("quickshell", "qs", ".quickshell-wra"): l = [u for u in l if u != "hyprpolkitagent.service"]
    return (True, "None") if not l else (None, ", ".join(l[:4]) + (f" and {len(l) - 4} more" if len(l) > 4 else ""))

@check("System", "Settings files that wait after updates")
def pacnew():
    l = [f for f in run("find", "/etc", "-name", "*.pacnew")[1].splitlines() if f]
    return (True, "None") if not l else (None, f"{len(l)}: " + ", ".join(os.path.basename(f) for f in l[:3]) + ". Compare them with pacdiff")

@check("System", "Package manager")
def pacman():
    lock = Path("/var/lib/pacman/db.lck")
    if not lock.exists(): return True, "Ready"
    busy = run("pgrep", "-x", "pacman|yay|paru|pamac|packagekitd")[1].strip()
    return (None, "Something is installing right now") if busy else (False, "Locked since an update was cut off")
@fix("Unlock")
def fix_pacman(): return root("pgrep -x 'pacman|yay|paru|pamac|packagekitd' >/dev/null && exit 1; rm -f /var/lib/pacman/db.lck").returncode == 0

@check("System", "Processor fixes")
def microcode():
    c = read("/proc/cpuinfo"); p = "intel-ucode" if "GenuineIntel" in c else "amd-ucode" if "AuthenticAMD" in c else ""
    if not p or "hypervisor" in c.split("\n\n")[0]: return
    return (True, p) if pkg(p) else (False, "Security fixes of the maker are missing", p)

@check("System", "Power modes")
def power():
    if not chassis(): return
    on = [u for u in ("power-profiles-daemon", "tuned", "tlp", "auto-cpufreq") if system(u) == "active"]
    if len(on) > 1 and not (set(on) <= {"tuned", "tuned-ppd"}): return False, " and ".join(on) + " work against each other"
    if on: return True, on[0]
    return (None, "power-profiles-daemon is there, but it does not start by itself") if pkg("power-profiles-daemon") else (None, "The battery lasts longer with one", "power-profiles-daemon")
@fix("Turn on")
def fix_power(): return root("systemctl enable --now power-profiles-daemon").returncode == 0

@check("System", "Logs")
def logs():
    m = re.search(r"take up ([\d.]+)([KMGT])", run("journalctl", "--disk-usage")[1])
    big = m and (m[2] == "T" or m[2] == "G" and float(m[1]) > 1.5)
    return (True, f"{m[1]} {m[2]}B" if m else "Small") if not big else (None, f"They use {m[1]} GB")
@fix("Shrink")
def fix_logs(): return root("journalctl --rotate --vacuum-size=300M").returncode == 0


# these only have an answer inside the desktop itself
INSIDE = ("copies", "fresh", "portal", "polkit", "notes", "idle", "fits", "cursor", "hardware", "x11", "sound", "playing")
def inside(): return bool(os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"))

def look():
    for i, group, name, f in CHECKS:
        if i in INSIDE and not inside(): continue
        try: r = f()
        except Exception as e: r = (None, "Could not be checked: " + str(e)[:80])
        if r is None: continue
        ok, note, *more = r
        install = more[0] if more else ""
        word = "" if ok else "Install" if install else FIXES[i][0] if i in FIXES and not (i == "swap" and not has("pacman")) else ""
        if i == "pacman" and ok is None or i == "sound" and "dummy" in note: word = word if install else ""
        print(json.dumps({"id": i, "group": group, "name": name, "ok": ok, "note": note, "fix": word, "install": install}), flush=True)
    print(json.dumps({"done": True}), flush=True)


# ---- for the installer. Only what is missing, and never what somebody set up in another way
def answer(i):
    try: return globals()[i]() or (True, "")
    except Exception: return True, ""
def booted(): return os.path.isdir("/run/systemd/system")
CARE = {"login": "the login screen (SDDM)", "clock": "the clock from the internet", "network": "NetworkManager", "blue": "Bluetooth", "power": "power modes", "swap": "compressed memory (zram)", "trim": "weekly SSD care", "folders": "your folders"}
def care():
    if not booted(): return ["folders"] if answer("folders")[0] is not True else []
    out = [i for i in CARE if answer(i)[0] is not True]
    # another program holds the connection: changing that now would cut the download, and the Wi-Fi password would be gone
    if any(system(u) == "active" for u in ("systemd-networkd", "dhcpcd", "connman", "iwd")) and "network" in out: out.remove("network")
    # two of them work against each other: which one goes is not for an installer to say
    if "power" in out and any(system(u) == "active" for u in ("tuned", "tlp", "auto-cpufreq")): out.remove("power")
    return out
def needs():
    out = []
    for i in ("microcode", "keyring", "letters", "rtkit", "country", "blue", "power", *(["login"] if booted() else [])):
        r = answer(i)
        if r[0] is not True and len(r) > 2: out += r[2].split()
    if booted() and answer("swap")[0] is not True: out.append("zram-generator")
    # the sound chip of newer laptops says nothing without its firmware
    if any(read(p).startswith("0x0401") for p in Path("/sys/bus/pci/devices").glob("*/class")): out.append("sof-firmware")
    return [p for p in dict.fromkeys(out) if not pkg(p)]
def ready():
    for i in care():
        # without its package there is nothing to turn on
        if i in ("login", "blue", "power") and len(answer(i)) > 2: print(f"   Not installed: {CARE[i]}. Later: ararya doctor fix", flush=True); continue
        try: ok = FIXES[i][1]()
        except Exception: ok = False
        print(f"   {'Turned on' if i != 'folders' else 'Made'}: {CARE[i]}" if ok else f"   Did not work: {CARE[i]}. Later: ararya doctor fix", flush=True)

def report(marks):
    n = bad = 0
    for i, group, name, f in CHECKS:
        if i in INSIDE and not inside(): continue
        try: r = f()
        except Exception: r = None
        if r is None: continue
        if r[0]: n += 1
        else: bad += 1; print(("@check " + ("fix " if r[0] is False else "note ") if marks else "   ") + f"{name}: {r[1]}")
    print(f"@checked {n} {bad}" if marks else f"   {n} checks are fine" + (f", {bad} to look at: ararya doctor" if bad else "") + ". The rest is checked in the desktop: ararya doctor")


if __name__ == "__main__":
    a = sys.argv[1:] or [""]
    if a[0] == "look": look()
    elif a[0] == "needs": print(*needs(), sep="\n", end="\n" if needs() else "")
    elif a[0] == "care": [print(CARE[i]) for i in care()]
    elif a[0] == "ready": ready()
    elif a[0] == "report": report("--marks" in a)
    elif a[0] == "fix" and len(a) == 2 and a[1] in FIXES: sys.exit(0 if FIXES[a[1]][1]() else 1)
    else: sys.exit(__doc__)
