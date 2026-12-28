#!/usr/bin/env python3
"""virt-manager for Ararya Emulator: libvirt, its network and the window.
  virt.py state        what is there (JSON, changes nothing)
  virt.py setup        in a terminal: packages, the service, the network. pacman and sudo ask there
  virt.py off          stops the service and its network; machines and packages stay
  virt.py trust | ask  manage machines without a password (group libvirt), or with one
  virt.py machines     only the packages for Ararya Emulator itself"""
import getpass, grp, json, os, shutil, subprocess, sys

NEED = ["virt-manager", "libvirt", "qemu-desktop", "dnsmasq", "nftables", "edk2-ovmf", "swtpm", "openbsd-netcat"]
MACHINES = ["qemu-system-x86", "qemu-ui-gtk", "qemu-ui-opengl", "qemu-audio-pipewire", "qemu-hw-display-virtio-vga", "qemu-hw-display-virtio-vga-gl", "qemu-hw-display-virtio-gpu", "qemu-hw-display-virtio-gpu-gl", "qemu-hw-usb-host", "edk2-ovmf", "swtpm"]
SOCKETS = ["libvirtd.socket", "libvirtd-ro.socket", "libvirtd-admin.socket"]
# where virt-manager looks: the computer's own machines, and the ones that run as you
URIS = ["qemu:///system", "qemu:///session"]


def run(*a, t=15):
    try: r = subprocess.run(a, capture_output=True, text=True, timeout=t, stdin=subprocess.DEVNULL, env=dict(os.environ, LC_ALL="C")); return r.returncode, r.stdout.strip()
    except (OSError, subprocess.TimeoutExpired): return 1, ""
def missing(p): return run("pacman", "-T", *([] if os.path.exists("/etc/pacman.conf") else ["--offered"]), *p, t=150)[1].split()
def member():
    try: return getpass.getuser() in grp.getgrnam("libvirt").gr_mem
    except KeyError: return False
def network():
    code, s = run("virsh", "-r", "-c", "qemu:///system", "net-info", "default")
    d = dict((x.strip() for x in l.split(":", 1)) for l in s.splitlines() if ":" in l)
    return code == 0 and d.get("Active") == "yes" and d.get("Autostart") == "yes"
def state():
    gone = missing(NEED); lib = bool(shutil.which("virsh"))
    on = lib and run("systemctl", "is-active", "libvirtd.socket")[1] == "active" and run("systemctl", "is-enabled", "libvirtd.socket")[1] == "enabled"
    net = on and network(); kvm = os.access("/dev/kvm", os.R_OK | os.W_OK)
    return {"installed": lib and bool(shutil.which("virt-manager")), "ready": not gone and on and net, "group": member(), "steps": [
        {"name": "Packages", "ok": not gone, "note": "All there" if not gone else "Missing: " + ", ".join(gone)},
        {"name": "Service", "ok": on, "note": "libvirt starts when it is needed" if on else "libvirt runs the machines"},
        {"name": "Network", "ok": net, "note": "Machines reach the internet through this computer" if net else "Gives machines internet through this computer"},
        {"name": "Virtualization", "ok": kvm, "note": "The processor helps" if kvm else "Turn on VT-x or SVM in the BIOS"}]}


def step(words, *a):
    print(f"\033[1;36m::\033[0m {words}", flush=True)
    if subprocess.run(a).returncode: raise SystemExit("That did not work. The reason is above.")
def install(p):
    gone = missing(p)
    if gone: step("Installing what is missing. pacman shows the list and asks first", "sudo", "pacman", "-S", "--needed", *gone)
def connections():
    """virt-manager opens with both; what you added yourself stays."""
    k = "org.virt-manager.virt-manager.connections"
    for name in ("uris", "autoconnect"):
        code, s = run("gsettings", "get", k, name)
        if code: return
        have = [x.strip().strip("'") for x in s.removeprefix("@as ").strip("[]").split(",") if x.strip()]
        run("gsettings", "set", k, name, "[" + ", ".join(f"'{u}'" for u in have + [u for u in URIS if u not in have]) + "]")
def setup():
    install(NEED)
    step("Turning on libvirt", "sudo", shutil.which("systemctl") or "systemctl", "enable", "--now", *SOCKETS)
    v = ["sudo", "virsh", "-q", "-c", "qemu:///system"]
    if "default" not in run("virsh", "-r", "-c", "qemu:///system", "net-list", "--all", "--name")[1].split():
        step("Making the network", *v, "net-define", "/usr/share/libvirt/networks/default.xml" if os.path.exists("/usr/share/libvirt/networks/default.xml") else "/etc/libvirt/qemu/networks/default.xml")
    step("Turning on the network", *v, "net-autostart", "default")
    if "default" not in run("virsh", "-r", "-c", "qemu:///system", "net-list", "--name")[1].split(): step("Starting it", *v, "net-start", "default")
    connections()
def off():
    v = ["sudo", "virsh", "-q", "-c", "qemu:///system"]
    busy = run("virsh", "-r", "-c", "qemu:///system", "list", "--name")[1].split("\n")
    if any(busy): raise SystemExit("Still running: " + ", ".join(busy) + ". Shut that down first.")
    if network(): step("Stopping the network", *v, "net-destroy", "default")
    step("Turning off libvirt", "sudo", shutil.which("systemctl") or "systemctl", "disable", "--now", *SOCKETS, "libvirtd.service")


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) == 2 else ""
    if what == "state": print(json.dumps(state())); sys.exit()
    me = getpass.getuser(); end = "Done."
    try:
        if what == "setup": setup()
        elif what == "off": off()
        elif what == "machines": install(MACHINES)
        elif what == "trust": step("Machines without a password", "sudo", "gpasswd", "-a", me, "libvirt")
        elif what == "ask": step("Machines ask for a password again", "sudo", "gpasswd", "-d", me, "libvirt")
        else: sys.exit(__doc__)
    except SystemExit as e:
        if what not in ("setup", "off", "machines", "trust", "ask"): raise
        end = str(e)
    except KeyboardInterrupt: end = "Stopped."
    print("\n" + end)
    if sys.stdin.isatty():
        try: input("Press Enter to close this window.")
        except (EOFError, KeyboardInterrupt): pass
    sys.exit(end != "Done.")
