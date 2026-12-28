#!/usr/bin/env python3
"""Printers for Ararya Shell Settings. CUPS does the work; its own page is http://localhost:631.
  printers.py list                       what is set up, and what waits to be printed (JSON)
  printers.py find                       printers on the network and on a cable
  printers.py add NAME ADDRESS           most printers since 2010 need no driver (IPP Everywhere, AirPrint)
  printers.py default|test|resume|remove NAME      cancel JOB
  printers.py setup                      installs and turns on what printing needs, as a job of job.py
Where CUPS wants an administrator, your password is asked in the shell's own dialog."""
import json, os, re, shutil, subprocess, sys, tempfile
from pathlib import Path

PACKS = ["cups", "cups-filters", "avahi", "nss-mdns", "ipp-usb"]
NAMES = Path(os.environ.get("ARARYA_NSS") or "/etc/nsswitch.conf")


def run(*a, t=25):
    try: r = subprocess.run(a, capture_output=True, text=True, errors="replace", timeout=t, stdin=subprocess.DEVNULL, start_new_session=True, env={**os.environ, "LC_ALL": "C"})
    except FileNotFoundError: return 127, "", f"{a[0]} is not installed"
    except subprocess.TimeoutExpired: return 124, "", "The printer did not answer in time"
    return r.returncode, r.stdout, r.stderr.strip()


def active(unit): return run("systemctl", "is-active", unit)[1].strip() == "active"
def missing():
    # another distribution may lack one of them, or have it inside another
    if not Path("/etc/pacman.conf").exists(): return run("pacman", "-T", "--offered", *PACKS, t=150)[1].split()
    have = run("pacman", "-Q", *PACKS)[1]
    got = {l.split()[0] for l in have.splitlines() if l}; return [p for p in PACKS if p not in got]
def mdns(): return bool(re.search(r"^hosts:.*\bmdns", NAMES.read_text(), re.M)) if NAMES.exists() else True


def everything():
    ready = active("cups.socket") or active("cups.service"); out = {"ready": ready, "finds": active("avahi-daemon.service"), "missing": [] if ready and not Path("/etc/pacman.conf").exists() else missing(), "names": mdns(), "printers": [], "jobs": []}
    if not ready: return out
    uris = dict(re.findall(r"^device for (\S+): (.+)$", run("lpstat", "-v")[1], re.M)); now = run("lpstat", "-d")[1].partition("destination: ")[2].strip()
    for block in re.split(r"^(?=printer )", run("lpstat", "-l", "-p")[1], flags=re.M):
        m = re.match(r"printer (\S+) (.*)", block)
        if not m: continue
        words = re.search(r"^\s+Description: (.*)$", block, re.M); alert = re.search(r"^\s+Alerts: (.*)$", block, re.M); lines = block.splitlines()
        why = lines[1].strip() if len(lines) > 1 and not re.match(r"\s+(Form|Description|Alerts|Content|Location|Connection|Interface|On fault|After|Users|Banner|Charset|Default|Printer types):?", lines[1]) else ""
        note = {"none": "", "media-empty": "Out of paper", "media-needed": "Needs paper", "media-jam": "Paper jam", "toner-low": "Low on toner", "toner-empty": "Out of toner", "marker-supply-low": "Low on ink", "marker-supply-empty": "Out of ink",
            "door-open": "Its door is open", "cover-open": "Its cover is open", "offline": "Not reachable", "connecting-to-device": "Connecting"}
        said = [note.get(re.sub(r"-(report|warning|error)$", "", x), "") for x in (alert[1].split() if alert else [])]
        out["printers"].append({"name": m[1], "title": (words[1].strip() if words else "") or m[1].replace("_", " "), "uri": uris.get(m[1], ""), "default": m[1] == now,
            "state": "paused" if "disabled" in m[2] else "printing" if "now printing" in m[2] else "ready", "note": next((x for x in said if x), "") or ("" if why.startswith("reason unknown") else why)})
    for l in run("lpstat", "-o")[1].splitlines():
        m = re.match(r"(\S+)-(\d+)\s+(\S+)\s+(\d+)\s+(.+)", l)
        if m: out["jobs"].append({"id": f"{m[1]}-{m[2]}", "printer": m[1], "size": int(m[4]), "time": m[5]})
    return out


def find():
    seen = {}
    if active("avahi-daemon.service"):
        for l in run("ippfind", "_ipps._tcp", "_ipp._tcp", "-T", "5", "--exec", "echo", "{service_name}\t{service_uri}\t{txt_ty}\t{txt_note}", ";", t=20)[1].splitlines():
            f = (l.split("\t") + [""] * 4)[:4]
            if f[1]: seen.setdefault(f[0], {"name": f[2] or f[0], "address": f[1], "where": f[3] or ("On a cable" if re.search(r"//localhost[.:/]", f[1]) else "On the network"), "easy": True})
    for l in run("lpinfo", "-v")[1].splitlines():
        kind, _, uri = l.partition(" ")
        m = re.match(r"usb://([^/]+)/([^?]+)", uri)
        if m and not any(s["where"] == "On a cable" for s in seen.values()):
            from urllib.parse import unquote; seen[uri] = {"name": f"{unquote(m[1])} {unquote(m[2])}", "address": uri, "where": "On a cable", "easy": False}
    have = {p["uri"] for p in everything()["printers"]}
    return [s for s in seen.values() if s["address"] not in have]


def admin(*a, t=60):
    """first as yourself, then with your password"""
    code, out, err = run(*a, t=t)
    if code and re.search(r"Forbidden|Unauthorized|Not authorized|not allowed|password", err, re.I): code, out, err = run("pkexec", *a, t=180)
    return code, "Not authorised. Nothing was changed" if code in (126, 127) and "not installed" not in err else err


def add(name, address):
    name = re.sub(r"[^\w-]+", "_", name, flags=re.A).strip("_")[:60] or "Printer"; address = address.strip()
    if re.fullmatch(r"[\w.-]+(:\d+)?", address): address = f"ipp://{address}/ipp/print"           # only a name or a number was typed
    if not re.match(r"(ipps?|https?|usb|dnssd|socket|lpd)://[^\s]+$", address): return {"error": "That does not look like the address of a printer, like 192.168.1.20"}
    names = [p["name"] for p in everything()["printers"]]; base, n = name, 2
    while name in names: name = f"{base}_{n}"; n += 1
    model = "everywhere"
    if not address.startswith(("ipp", "dnssd", "http")):
        return {"error": "This printer needs a driver of its maker. Look for its name in Ararya Store, then add it at localhost:631", "driver": True}
    code, err = admin("lpadmin", "-p", name, "-E", "-v", address, "-m", model)
    if code: return {"error": re.sub(r"^lpadmin: ", "", err.splitlines()[-1]) if err else "It could not be added"}
    if not names: run("lpoptions", "-d", name)
    return {"done": name}


# a service has to belong to the system: a program that came along from Nix is not one. Some systems let only root run it, so being there is enough
def there(prog): return any(os.path.lexists(f"{d}/{prog}") for d in "/usr/bin:/usr/sbin:/bin:/sbin:/usr/libexec:/usr/local/bin:/usr/local/sbin:/run/current-system/sw/bin:/run/current-system/profile/bin:/run/current-system/profile/sbin".split(":"))
def asroot(*a): return ["sudo", shutil.which(a[0]) or a[0], *a[1:]]          # sudo looks in fewer places than you do
def setup():
    """inside a job: sudo is the job's own, with one password"""
    lack = missing()
    if lack: subprocess.run(["sudo", "pacman", "-S", "--needed", "--noconfirm", "--", *lack], check=True)
    if not there("cupsd"): print("Not available for this distribution: CUPS, the print service. Install it the way your system does, then try again"); sys.exit(1)
    finds = bool(there("avahi-daemon"))
    if not finds: print("Printers on the network are not found by themselves here, because Avahi is missing. Add them by their address")
    if finds and os.access(NAMES.resolve(), os.F_OK) and not str(NAMES.resolve()).startswith(("/gnu/", "/nix/")) and not mdns(): subprocess.run(["sudo", "sed", "-i.before-printing", r"/^hosts:/s/\(resolve\|dns\)\b/mdns_minimal [NOTFOUND=return] \1/", str(NAMES)], check=True)      # finds printers by their .local name
    subprocess.run(asroot("systemctl", "enable", "--now", "cups.socket", *(["avahi-daemon.service"] if finds else [])), check=True)
    print("==> Printing is ready")


def main(a):
    what = a[0] if a else "list"
    if what == "list": return everything()
    if what == "find": return find()
    if what == "setup": return setup()
    if what == "add" and len(a) > 2: return add(a[1], a[2])
    if what == "cancel" and len(a) > 1:
        code, err = admin("cancel", a[1]); return {"error": err or "It could not be stopped"} if code else {"done": a[1]}
    if len(a) < 2 or a[1] not in [p["name"] for p in everything()["printers"]]: return {"error": "No such printer"}
    name = a[1]
    if what == "default": code, _, err = run("lpoptions", "-d", name)
    elif what == "remove": code, err = admin("lpadmin", "-x", name)
    elif what == "resume":
        code, err = admin("cupsenable", name)
        if not code: code, err = admin("cupsaccept", name)
    elif what == "test":
        sheet = next((p for p in ("/usr/share/cups/data/default-testpage.pdf", "/usr/share/cups/data/testprint") if os.path.exists(p)), "")
        if sheet: code, _, err = run("lp", "-d", name, "-t", "Test page", sheet)
        else:
            with tempfile.NamedTemporaryFile("w", suffix=".txt") as f: f.write(f"This page came from {name}.\nPrinting works.\n"); f.flush(); code, _, err = run("lp", "-d", name, "-t", "Test page", f.name)
    else: return {"error": __doc__}
    return {"error": err or "That did not work"} if code else {"done": name}


if __name__ == "__main__":
    got = main(sys.argv[1:])
    if got is not None: print(json.dumps(got))
