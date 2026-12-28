#!/usr/bin/env python3
"""Folders over the network, for Ararya Shell Settings: those of others, and yours for others. The language is SMB, so Windows, macOS and phones join in.
  folders.py list | find
  folders.py open ADDRESS [NAME]       opens it in the file manager; with a name it is also kept in the sidebar
  folders.py forget ADDRESS
  folders.py share JSON                {folders: [{name, path, write}]}: all of them as they should be. A new password comes on stdin
  folders.py setup                     installs what sharing needs, as a job of job.py
  folders.py root JSON                 the part that needs an administrator (pkexec)
Yours are written to /etc/samba/ararya.conf. What you wrote in smb.conf yourself stays as it is."""
import html, ipaddress, json, os, pwd, re, shutil, socket, subprocess, sys
from pathlib import Path
from urllib.parse import quote, unquote, urlparse

ETC = Path(os.environ.get("ARARYA_SAMBA") or "/etc/samba")
MAIN, OURS, LINE = ETC / "smb.conf", ETC / "ararya.conf", f"include = {ETC}/ararya.conf"
PLACES = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share") / "user-places.xbel"
PACKS = ["samba", "wsdd", "avahi"]
MADE = "# written by Ararya Shell"
BASE = f"""{MADE}: only computers at home are answered, and only with a password
[global]
   workgroup = WORKGROUP
   server string = %h
   server role = standalone server
   server min protocol = SMB2_10
   map to guest = Never
   disable netbios = yes
   smb ports = 445
   hosts allow = 127.0.0.1 10.0.0.0/8 172.16.0.0/12 192.168.0.0/16 ::1 fe80::/10 fd00::/8
   hosts deny = ALL
   load printers = no
   printcap name = /dev/null
   disable spoolss = yes
"""


def run(*a, t=20, **k):
    try: r = subprocess.run(a, capture_output=True, text=True, errors="replace", timeout=t, env={**os.environ, "LC_ALL": "C"}, **(k or {"stdin": subprocess.DEVNULL})); return r.returncode, r.stdout, r.stderr.strip()
    except FileNotFoundError: return 127, "", f"{a[0]} is not installed"
    except subprocess.TimeoutExpired: return 124, "", "It took too long"
# Debian calls it smbd, and Ubuntu has the other name as a link, which systemd does not turn on
SMB = next((n for n in ("smb.service", "smbd.service") if any((Path(d) / n).exists() and not (Path(d) / n).is_symlink() for d in ("/usr/lib/systemd/system", "/lib/systemd/system", "/etc/systemd/system"))), "smb.service")
os.environ["PATH"] = os.environ.get("PATH", "/usr/bin") + ":/usr/sbin:/sbin:/usr/local/lib/ararya/services"      # as root it starts with a short one
def active(u): return run("systemctl", "is-active", u)[1].strip() == "active"
def read(p):
    try: return p.read_text(errors="replace")
    except OSError: return ""


def sections(text):
    out, now = [], None
    for l in text.splitlines():
        l = l.strip()
        if m := re.match(r"\[(.+)\]$", l): now = {"name": m[1]}; out.append(now)
        elif now is not None and "=" in l and l[0] not in "#;": k, v = l.split("=", 1); now[" ".join(k.lower().split())] = v.strip()
    return [s for s in out if s["name"].lower() not in ("global", "homes", "printers", "print$")]


def places():
    out = []
    for m in re.finditer(r'<bookmark href="([^"]+)"[^>]*>(.*?)</bookmark>', read(PLACES), re.S):
        at = html.unescape(m[1])
        if at.startswith(("smb://", "sftp://", "ftp://", "webdav")) and at != "smb:/": t = re.search(r"<title>(.*?)</title>", m[2], re.S); out.append({"address": at, "name": html.unescape(t[1]) if t else at})
    return out


def here():
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s: s.connect(("192.0.2.1", 9)); return s.getsockname()[0]          # nothing is sent
    except OSError: return ""


def shut_out(ip):
    """smb.conf may let in fewer computers than there are here"""
    allow = re.search(r"^\s*hosts\s+allow\s*=\s*(.+)$", read(MAIN), re.M | re.I)
    if not allow or not ip: return ""
    for x in re.split(r"[\s,]+", allow[1].strip()):
        try:
            if ipaddress.ip_address(ip) in ipaddress.ip_network(x + "0/24" if x.endswith(".") and x.count(".") == 3 else x, strict=False) or x.upper() == "ALL": return ""
        except ValueError:
            if x.upper() == "ALL" or x.endswith(".") and ip.startswith(x): return ""
    return allow[1].strip()


def everything():
    have = {l.split()[0] for l in run("pacman", "-Q", *PACKS)[1].splitlines() if l}
    mine = [{"name": s["name"], "path": s.get("path", ""), "write": s.get("read only", "yes").lower() == "no", "gone": not os.path.isdir(s.get("path", ""))} for s in sections(read(OURS))]
    return {"missing": [p for p in PACKS if p not in have] if Path("/etc/pacman.conf").exists() else [] if active(SMB) else run("pacman", "-T", "--offered", *PACKS, t=150)[1].split(), "on": active(SMB), "seen": active("wsdd.service"), "folders": mine,
        "others": [{"name": s["name"], "path": s.get("path", "")} for s in sections(read(MAIN))], "places": places(), "host": socket.gethostname(), "ip": (ip := here()), "only": shut_out(ip), "user": pwd.getpwuid(os.getuid()).pw_name, "password": f"{MADE}, password set" in read(OURS)}


def find():
    out = {}
    for l in run("avahi-browse", "-rtp", "_smb._tcp", t=8)[1].splitlines():
        f = l.split(";")
        if f[0] == "=" and len(f) > 8: name = re.sub(r"\\(\d{3})", lambda m: chr(int(m[1])), f[3]); out.setdefault(name, {"name": name, "address": f"smb://{f[7] if ':' not in f[7] else f[6]}/"})
    mine = socket.gethostname().lower()
    return [x for x in out.values() if x["name"].lower() != mine]


def clean(address):
    a = address.strip().replace("\\", "/")
    if a.startswith("//"): a = "smb:" + a
    if "://" not in a: a = "smb://" + a.lstrip("/")
    u = urlparse(a)
    if u.scheme not in ("smb", "sftp", "ftp", "webdav", "webdavs") or not u.hostname or re.search(r"[\x00-\x1f]", a): return ""
    who = quote(unquote(u.username)) + "@" if u.username else ""            # a password in the address is left out: it would be written down
    return f"{u.scheme}://{who}{u.hostname}{f':{u.port}' if u.port else ''}{quote(unquote(u.path)) or '/'}"


def keep(address, name=None):
    text = read(PLACES) or '<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE xbel>\n<xbel xmlns:bookmark="http://www.freedesktop.org/standards/desktop-bookmarks" xmlns:kdepriv="http://www.kde.org/kdepriv" xmlns:mime="http://www.freedesktop.org/standards/shared-mime-info">\n</xbel>\n'
    text = re.sub(r'\s*<bookmark href="([^"]+)"[^>]*>.*?</bookmark>', lambda m: "" if html.unescape(m[1]) == address else m[0], text, flags=re.S)
    if name is not None:
        one = f' <bookmark href="{html.escape(address)}">\n  <title>{html.escape(name)}</title>\n  <info>\n   <metadata owner="http://freedesktop.org">\n    <bookmark:icon name="folder-remote"/>\n   </metadata>\n  </info>\n </bookmark>\n'
        text = text.replace("</xbel>", one + "</xbel>")
    if "</xbel>" not in text: return
    PLACES.parent.mkdir(parents=True, exist_ok=True); t = PLACES.with_suffix(".new"); t.write_text(text); t.replace(PLACES)


def checked(folders, uid):
    """what may be shared: folders that are really yours"""
    home, out, names = Path(pwd.getpwuid(uid).pw_dir), [], set()
    for f in folders:
        name, path = str(f["name"]).strip(), os.path.realpath(str(f["path"]))
        if not re.fullmatch(r"[\w][\w .-]{0,40}", name) or name.lower() in ("global", "homes", "printers", "ipc$") or name.lower() in names: raise ValueError(f"“{name}” can not be used as a name")
        if re.search(r"[\x00-\x1f%]", path) or not os.path.isabs(path): raise ValueError("That folder has a name that can not be shared")
        if not os.path.isdir(path): raise ValueError(f"{path} is not there")
        if os.stat(path).st_uid != uid: raise ValueError(f"{path} is not yours")
        inside = Path(path).relative_to(home).parts if Path(path).is_relative_to(home) else None
        if inside is not None and (not inside or any(p.startswith(".") for p in inside)): raise ValueError("Your whole home and hidden folders hold passwords and keys. Choose a folder inside it")
        names.add(name.lower()); out.append((name, path, bool(f.get("write"))))
    return out


def root(d):
    uid = int(os.environ.get("PKEXEC_UID") or os.environ.get("ARARYA_UID") or -1); user = pwd.getpwuid(uid).pw_name; folders = checked(d["folders"], uid)
    word = sys.stdin.readline().rstrip("\n") if d.get("password") else ""; before = {p: p.read_bytes() if p.exists() else None for p in (MAIN, OURS)}; known = f"{MADE}, password set" in read(OURS)
    ETC.mkdir(exist_ok=True)
    try:
        if not MAIN.exists(): MAIN.write_text(BASE)
        text = read(MAIN)
        if folders and LINE not in text:
            shutil.copy2(MAIN, MAIN.with_name("smb.conf.before-ararya")); MAIN.write_text(text.rstrip() + f"\n\n# folders shared in Ararya Shell Settings\n{LINE}\n")
        OURS.write_text(MADE + (", password set" if word or known else "") + "\n" + "".join(f"[{n}]\n   path = {p}\n   valid users = {user}\n   force user = {user}\n   read only = {'no' if w else 'yes'}\n   browseable = yes\n" for n, p, w in folders))
        code, _, err = run("testparm", "-s", str(MAIN))
        # some distributions make its folders only when it starts
        if code and (lack := re.findall(r"directory (/(?:var|run)/\S+) does not exist", err)):
            for d_ in lack: Path(d_).mkdir(parents=True, exist_ok=True)
            code, _, err = run("testparm", "-s", str(MAIN))
        if code: raise ValueError("Samba does not accept its settings: " + next((l for l in err.splitlines() if "ERROR" in l), (err.splitlines() or ["?"])[-1]))
        if word:
            code, _, err = run("smbpasswd", "-s", "-a", user, input=f"{word}\n{word}\n")
            if code: raise ValueError(err.splitlines()[-1] if err else "The password was not accepted")
            run("smbpasswd", "-e", user)
    except (OSError, ValueError):
        for p, b in before.items():
            if b is None: p.unlink(missing_ok=True)
            else: p.write_bytes(b)
        raise
    if folders:
        for u in (SMB, "wsdd.service"):
            if u == SMB or shutil.which("wsdd"):
                code, _, err = run("systemctl", "enable", "--now", u)
                if code and u == SMB: raise ValueError("Samba did not start. " + (err.splitlines() or [""])[-1])
        run("smbcontrol", "smbd", "reload-config")
    elif not sections(read(MAIN)): run("systemctl", "disable", "--now", SMB, "wsdd.service")          # nothing left to share
    else: run("smbcontrol", "smbd", "reload-config")
    return {"done": True}


def main(a):
    what = a[0] if a else "list"
    if what == "list": return everything()
    if what == "find": return find()
    if what == "open" and len(a) > 1:
        at = clean(a[1])
        if not at: return {"error": "That is not an address, like \\\\COMPUTER\\folder or smb://192.168.1.10/folder"}
        if len(a) > 2: keep(at, a[2].strip() or unquote(at.split("://")[1].rstrip("/")))
        subprocess.Popen(["dolphin", "--new-window", at] if shutil.which("dolphin") else ["xdg-open", at], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        return {"done": at}
    if what == "forget" and len(a) > 1: keep(a[1]); return {"done": a[1]}
    if what == "setup":
        lack = everything()["missing"]
        if lack: subprocess.run(["sudo", "pacman", "-S", "--needed", "--noconfirm", "--", *lack], check=True)
        path = "/usr/bin:/usr/sbin:/bin:/sbin:/usr/libexec:/usr/local/bin:/usr/local/sbin:/run/current-system/sw/bin:/run/current-system/profile/bin:/run/current-system/profile/sbin"          # not one that came along from Nix
        if not any(os.path.lexists(f"{d}/smbd") for d in path.split(":")): print("Not available for this distribution: Samba. Install it the way your system does, then try again"); sys.exit(1)
        # others see the computer by its name with it; sharing works without
        if shutil.which("avahi-daemon", path=path): subprocess.run(["sudo", shutil.which("systemctl") or "systemctl", "enable", "--now", "avahi-daemon.service"])
        print("==> Sharing is ready"); return None
    if what in ("share", "root") and len(a) > 1:
        try:
            d = json.loads(a[1])
            if what == "root": return root(d)
            checked(d["folders"], os.getuid()); word = sys.stdin.readline() if d.get("password") else None
        except (ValueError, KeyError, OSError) as e: return {"error": str(e)}
        code, out, err = run(*(os.environ.get("ARARYA_ROOT") or "pkexec").split(), "python3", "-I", str(Path(__file__).resolve()), "root", json.dumps(d), t=300, **({"input": word} if word is not None else {}))
        try: return json.loads(out.strip().splitlines()[-1])
        except (ValueError, IndexError): return {"error": "Not authorised. Nothing was changed" if code in (126, 127) else "That did not work"}
    return {"error": __doc__}


if __name__ == "__main__":
    got = main(sys.argv[1:])
    if got is not None: print(json.dumps(got))
