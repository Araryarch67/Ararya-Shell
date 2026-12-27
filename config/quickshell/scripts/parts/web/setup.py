"""Things that need the password, in a terminal."""
import subprocess
from pathlib import Path
from . import config, power, projects, server, systemd, versions
from .base import DATA, HOME, HTTP, HTTPS, MINE, missing, NEED, ROOTDIR, run, SERVICES, short, Stop, text

def step(words, *a, **k):
    print(f"\033[1;36m::\033[0m {words}", flush=True)
    if subprocess.run([str(x) for x in a], **k).returncode: raise Stop("That did not work. The reason is above.")

def sockets():
    """Ports 80 and 443 belong to the system. A small helper of systemd hands them on, so the web server itself never needs more rights than you have."""
    out = {}
    for n, a, b in (("http", 80, HTTP), ("https", 443, HTTPS)):
        out[f"ararya-dev-{n}.socket"] = f"{MINE}\n[Unit]\nDescription=Ararya Dev: port {a}, only from this computer\n\n[Socket]\nListenStream=127.0.0.1:{a}\nListenStream=[::1]:{a}\n\n[Install]\nWantedBy=sockets.target\n"
        out[f"ararya-dev-{n}.service"] = f"{MINE}\n[Unit]\nDescription=Ararya Dev: hands port {a} to {b}\nRequires=ararya-dev-{n}.socket\n\n[Service]\nExecStart=/usr/lib/systemd/systemd-socket-proxyd --exit-idle-time=5min 127.0.0.1:{b}\nDynamicUser=yes\nPrivateTmp=yes\nProtectHome=yes\nNoNewPrivileges=yes\n"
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
        if systemd.listens(a) and not projects.ports80(): print(f"   Port {a} is in use by another program. Your sites get addresses with :{HTTP} instead."); break
    else:
        if any(text(ROOTDIR / n) != s for n, s in sockets().items()):
            for n, s in sockets().items(): step(f"Writing {ROOTDIR / n}", "sudo", "tee", ROOTDIR / n, input=s.encode(), stdout=subprocess.DEVNULL)
            step("Reading them", "sudo", "systemctl", "daemon-reload")
        step("Opening ports 80 and 443, only for this computer", "sudo", "systemctl", "enable", "--now", "ararya-dev-http.socket", "ararya-dev-https.socket")
    Path(config.load()["parks"][0] if config.load()["parks"] else HOME / "Sites").mkdir(parents=True, exist_ok=True)
    with config.change(): pass
    versions._php_reset(); server.apply(config.load(), True)

def stores(): return [d for d in (HOME / ".pki/nssdb", HOME / ".local/share/pki/nssdb") if (d / "cert9.db").exists()]

def trust(on):
    f = DATA / "ca/root.crt"; mark = DATA / "ca/trusted"
    if on:
        server.authority(); print("   Browsers will accept the certificates Ararya Dev makes for your own sites.\n   It can only vouch for names that end in .localhost, and its key stays in " + short(DATA / "ca") + ".")
        step("Telling the system", "sudo", "trust", "anchor", "--store", f)
        for d in stores(): run("certutil", "-d", f"sql:{d}", "-A", "-t", "C,,", "-n", "Ararya Dev", "-i", f)       # Chromium and its family
        mark.write_text(text(f)); print("   Restart your browser once.")
    elif f.exists():
        step("Telling the system", "sudo", "trust", "anchor", "--remove", f); mark.unlink(missing_ok=True)
        for d in stores(): run("certutil", "-d", f"sql:{d}", "-D", "-n", "Ararya Dev")

def off():
    power.halt(); step("Closing ports 80 and 443", "sudo", "systemctl", "disable", "--now", "ararya-dev-http.socket", "ararya-dev-https.socket", "ararya-dev-http.service", "ararya-dev-https.service")
    step("Removing the helpers", "sudo", "rm", "-f", *[ROOTDIR / n for n in sockets()])
    if server.trusted(): trust(False)
    print("   Your sites, databases and packages stay.")
