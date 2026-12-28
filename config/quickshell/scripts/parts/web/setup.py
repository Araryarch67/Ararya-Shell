"""Things that need the password, in a terminal."""
import os, shutil, subprocess
from pathlib import Path
from . import config, power, projects, server, systemd, versions
from .places import near
from .base import BIN, DATA, HOME, HTTP, HTTPS, MINE, missing, NEED, ROOTDIR, run, SERVICES, short, Stop, text

def step(words, *a, **k):
    print(f"\033[1;36m::\033[0m {words}", flush=True)
    if subprocess.run([str(x) for x in a], **k).returncode: raise Stop("That did not work. The reason is above.")

def admin(*a):
    """sudo looks in fewer places than you do, so it gets the whole name"""
    return ["sudo", shutil.which(a[0]) or a[0], *a[1:]]

def fixed(): return os.path.realpath(ROOTDIR).startswith(("/nix/store", "/gnu/store"))          # NixOS: services come from its configuration only

def sockets():
    """Ports 80 and 443 belong to the system. A small helper of systemd hands them on, so the web server itself never needs more rights than you have."""
    out = {}; at = near(("systemctl", "lib/systemd/systemd-socket-proxyd"), "/usr/lib/systemd/systemd-socket-proxyd", "/lib/systemd/systemd-socket-proxyd")
    # SELinux lets the helper have a few ports only, and goes by the program that a service starts. Started through the loader it is one like any other
    ld = next((str(p) for d in ("/lib64", "/lib") for p in sorted(Path(d).glob("ld-linux*.so*"))), "") if Path("/sys/fs/selinux/enforce").exists() else ""
    go = lambda b: f"/bin/sh -c 'exec {ld} {at} --exit-idle-time=5min 127.0.0.1:{b}'" if ld else f"{at} --exit-idle-time=5min 127.0.0.1:{b}"
    guard = "User=nobody" if Path("/sys/fs/selinux/enforce").exists() else "DynamicUser=yes\nNoNewPrivileges=yes"
    for n, a, b in (("http", 80, HTTP), ("https", 443, HTTPS)):
        out[f"ararya-dev-{n}.socket"] = f"{MINE}\n[Unit]\nDescription=Ararya Dev: port {a}, only from this computer\n\n[Socket]\nListenStream=127.0.0.1:{a}\nListenStream=[::1]:{a}\n\n[Install]\nWantedBy=sockets.target\n"
        out[f"ararya-dev-{n}.service"] = f"{MINE}\n[Unit]\nDescription=Ararya Dev: hands port {a} to {b}\nRequires=ararya-dev-{n}.socket\n\n[Service]\nExecStart={go(b)}\n{guard}\nPrivateTmp=yes\nProtectHome=yes\n"
    return out

def install(p):
    gone = missing(p)
    if gone: step("Installing what is missing. pacman shows the list and asks first", "sudo", "pacman", "-S", "--needed", *gone)

def setup(what=""):
    if what:
        extra = {"legacy": ["php-legacy", "php-legacy-fpm", "php-legacy-sqlite", "php-legacy-gd", "php-legacy-pgsql"], "xdebug": ["xdebug"], "share": ["cloudflared"], "apache": ["apache"], "nginx": ["nginx"], "mise": ["mise"], "phpmyadmin": ["phpmyadmin"], **{k: v["need"] for k, v in SERVICES.items() if not v.get("aur")}}
        if what in SERVICES and SERVICES[what].get("aur"): raise Stop(f"{SERVICES[what]['name']} is not in Arch itself, only in the AUR: " + " ".join(SERVICES[what]["need"]))
        if what not in extra: raise Stop("There is: " + ", ".join(extra))
        install(extra[what]); versions._php = None; server.apply(config.load()); return
    install(NEED)
    for a in (80, 443):
        if fixed(): print(f"   Ports 80 and 443 belong to the configuration of this system, so your sites get addresses with :{HTTP}."); break
        if systemd.listens(a) and not projects.ports80(): print(f"   Port {a} is in use by another program. Your sites get addresses with :{HTTP} instead."); break
    else:
        if any(text(ROOTDIR / n) != s for n, s in sockets().items()):
            if not ROOTDIR.is_dir(): step(f"Making {ROOTDIR}", "sudo", "mkdir", "-p", ROOTDIR)
            for n, s in sockets().items(): step(f"Writing {ROOTDIR / n}", "sudo", "tee", ROOTDIR / n, input=s.encode(), stdout=subprocess.DEVNULL)
            step("Reading them", *admin("systemctl", "daemon-reload"))
        step("Opening ports 80 and 443, only for this computer", *admin("systemctl", "enable", "--now", "ararya-dev-http.socket", "ararya-dev-https.socket"))
    Path(config.load()["parks"][0] if config.load()["parks"] else HOME / "Sites").mkdir(parents=True, exist_ok=True)
    with config.change(): pass
    versions._php_reset(); server.apply(config.load(), True)

ANCHOR = Path("/usr/local/share/ca-certificates/ararya-dev.crt")
def way():
    """how this system learns to trust a certificate: with p11-kit, like Debian, or not at all"""
    if shutil.which("trust") and any(Path(x).is_dir() for x in ("/etc/ca-certificates/trust-source", "/etc/pki/ca-trust/source", "/etc/pki/trust/anchors")): return "trust"
    return "folder" if (BIN / "update-ca-certificates").exists() else ""
def stores():
    """Chromium and its family, and Firefox where it does not ask the system"""
    l = [HOME / ".pki/nssdb", HOME / ".local/share/pki/nssdb"]
    if way() != "trust": l += [d for at in (".mozilla/firefox", ".config/mozilla/firefox") for d in (HOME / at).glob("*/")]
    return [d for d in l if (d / "cert9.db").exists()]

def system(f, on=True):
    w = way()
    if w == "trust": step("Telling the system", *admin("trust", "anchor", "--store" if on else "--remove", f))
    elif w == "folder":
        if on: step("Telling the system", "sudo", "install", "-Dm644", f, ANCHOR)
        else: step("Telling the system", "sudo", "rm", "-f", ANCHOR)
        step("Making its list again", "sudo", BIN / "update-ca-certificates", *([] if on else ["--fresh"]))
    else: print("   This system reads its certificates from its configuration, so only your browsers learn about it.")

def trust(on):
    f = DATA / "ca/root.crt"; mark = DATA / "ca/trusted"
    if on:
        server.authority(); print("   Browsers will accept the certificates Ararya Dev makes for your own sites.\n   It can only vouch for names that end in .localhost, and its key stays in " + short(DATA / "ca") + ".")
        system(f)
        for d in stores(): run(BIN / "certutil", "-d", f"sql:{d}", "-A", "-t", "C,,", "-n", "Ararya Dev", "-i", f)       # Chromium and its family
        mark.write_text(text(f)); print("   Restart your browser once.")
    elif f.exists():
        system(f, False); mark.unlink(missing_ok=True)
        for d in stores(): run(BIN / "certutil", "-d", f"sql:{d}", "-D", "-n", "Ararya Dev")

def off():
    power.halt()
    if any((ROOTDIR / n).exists() for n in sockets()): step("Closing ports 80 and 443", *admin("systemctl", "disable", "--now", "ararya-dev-http.socket", "ararya-dev-https.socket", "ararya-dev-http.service", "ararya-dev-https.service"))
    if any((ROOTDIR / n).exists() for n in sockets()): step("Removing the helpers", "sudo", "rm", "-f", *[ROOTDIR / n for n in sockets()])
    if server.trusted(): trust(False)
    print("   Your sites, databases and packages stay.")
