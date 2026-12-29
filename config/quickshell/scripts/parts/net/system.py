"""The DNS of the whole computer. Runs as root, and puts everything back when names are not found afterwards.
Encrypted through systemd-resolved; without that the plain way, by NetworkManager."""
import json, os, re, subprocess, sys, time
from pathlib import Path
from . import cable

ROOT = Path(os.environ.get("ARARYA_AT") or "/")
RESOLVED, NM = ROOT / "etc/systemd/resolved.conf.d/90-ararya.conf", ROOT / "etc/NetworkManager/conf.d/91-ararya-dns.conf"
LINK, STUB, KEPT = ROOT / "etc/resolv.conf", "/run/systemd/resolve/stub-resolv.conf", ROOT / "var/lib/ararya/dns.json"
class Bad(Exception): pass


def run(*a, t=40):
    try: r = subprocess.run(a, capture_output=True, text=True, timeout=t, stdin=subprocess.DEVNULL); return r.returncode, r.stdout + r.stderr
    except (OSError, subprocess.TimeoutExpired) as e: return 127, str(e)
def read(p):
    try: return p.read_text()
    except OSError: return ""
def write(p, text): p.parent.mkdir(parents=True, exist_ok=True); p.write_text(text); p.chmod(0o644)
def resolved():
    """the service is here, and systemd runs"""
    return (ROOT / "run/systemd/system").is_dir() and any((ROOT / d / "systemd/systemd-resolved").exists() for d in ("usr/lib", "lib", "run/current-system/sw/lib"))
def fixed(): return (ROOT / "etc/NIXOS").exists()
def networkmanager(): return (ROOT / "etc/NetworkManager").is_dir()
def now(): return json.loads(m[1]) if (m := re.search(r"^# ararya: (.+)$", read(RESOLVED) or read(NM), re.M)) else None


def finds(encrypted):
    """names are found, and the way that was meant"""
    if ROOT != Path("/"): return os.environ.get("ARARYA_FINDS", "1") == "1"
    end = time.monotonic() + 15
    while time.monotonic() < end:
        for n in ("example.com", "wikipedia.org", "archlinux.org"):
            if encrypted: code, text = run("resolvectl", "query", "--cache=no", n, t=8); ok = code == 0 and "encrypted transport: yes" in text
            else: ok = run(sys.executable, "-I", "-c", "import socket, sys; socket.getaddrinfo(sys.argv[1], 443)", n, t=8)[0] == 0
            if ok: return True
        time.sleep(1)
    return False


def remember():
    if KEPT.exists(): return
    link = os.readlink(LINK) if LINK.is_symlink() else None
    write(KEPT, json.dumps({"link": link, "text": None if link else read(LINK), "enabled": run("systemctl", "is-enabled", "systemd-resolved")[1].strip() == "enabled"}))
def point(link, text):
    """a new /etc/resolv.conf in one step, so that there is always one"""
    new = LINK.with_name("resolv.conf.ararya"); new.unlink(missing_ok=True)
    new.symlink_to(link) if link else (new.write_text(text or ""), new.chmod(0o644))
    os.replace(new, LINK)
def reload(): run("systemctl", "reload", "NetworkManager") if (ROOT / "run/systemd/system").is_dir() else run("nmcli", "general", "reload")


def automatic():
    """as it was before Ararya Shell changed it"""
    RESOLVED.unlink(missing_ok=True); NM.unlink(missing_ok=True); old = json.loads(read(KEPT) or "null")
    if old:
        if resolved() and not old["enabled"]: run("systemctl", "disable", "--now", "systemd-resolved")
        elif resolved(): run("systemctl", "restart", "systemd-resolved")
        point(old["link"], old["text"])
    reload()
    if old and not resolved() and not cable.mend(3): point(old["link"], old["text"])
    KEPT.unlink(missing_ok=True)


def use(c):
    """c: {id, name, servers, tls}; tls is the name on the certificate, or nothing for the plain way"""
    if fixed(): raise Bad("On NixOS this belongs in your configuration: services.resolved")
    if not networkmanager(): raise Bad("This needs NetworkManager")
    head = f"# Written by Ararya Shell Settings\n# ararya: {json.dumps(c)}\n"; before = now(); remember()
    if c["tls"]:
        if not resolved(): raise Bad("Encrypted DNS needs systemd-resolved")
        write(RESOLVED, head + "[Resolve]\nDNS=" + " ".join(f"{s}#{c['tls']}" for s in c["servers"]) + "\nFallbackDNS=\nDomains=~.\nDNSOverTLS=yes\nMulticastDNS=no\nLLMNR=no\n")
        write(NM, "# Written by Ararya Shell Settings\n[main]\ndns=systemd-resolved\n")
        code, text = run("systemctl", "enable", "systemd-resolved"); code = code or run("systemctl", "restart", "systemd-resolved")[0]; point(STUB, None); reload()
    else:
        if before and before["tls"]: automatic(); remember()
        code = 0; write(NM, head + "[global-dns-domain-*]\nservers=" + ",".join(c["servers"]) + "\n"); reload()
    if code or not finds(bool(c["tls"])):
        automatic()
        raise Bad(f"{c['name']} did not find any names from here, so everything is as before")
