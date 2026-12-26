#!/usr/bin/env python3
"""USB drives, memory cards and discs for the shell (services/Usb.qml).
  usb.py list            what is plugged in (JSON)
  usb.py open DEV        mounts it and opens it in the file manager
  usb.py unlock DEV      opens an encrypted one; the password comes on stdin
  usb.py eject DISK      writes what is still waiting, and lets go of it
The work is done by udisks, which lets you do this with your own drives without a password."""
import json, os, re, subprocess, sys
from pathlib import Path

HOLDS = ("/", "/boot", "/efi", "/boot/efi", "/home", "/usr", "/var", "/nix", "[SWAP]")          # the computer itself lives here
PLAY = bool(os.environ.get("ARARYA_USB_LOOP"))           # the tests use an image file as a drive


def run(*a, stdin=None, t=600):
    try: r = subprocess.run(a, input=stdin, capture_output=True, text=True, timeout=t, env={**os.environ, "LC_ALL": "C"}, **({} if stdin is not None else {"stdin": subprocess.DEVNULL}))
    except (OSError, subprocess.TimeoutExpired) as e: return 127, str(e)
    return r.returncode, (r.stdout + r.stderr).strip()


def every(node):
    yield node
    for c in node.get("children") or []: yield from every(c)


def tree():
    code, out = run("lsblk", "-J", "-b", "-o", "NAME,PATH,TYPE,FSTYPE,LABEL,PARTLABEL,SIZE,FSAVAIL,MOUNTPOINTS,RM,HOTPLUG,TRAN,VENDOR,MODEL", t=20)
    try: return json.loads(out)["blockdevices"]
    except (ValueError, KeyError): return []


def soldered(path):
    try: return Path("/sys/class/block", os.path.basename(path), "device/type").read_text().strip() == "MMC"      # storage on the board, not a card
    except OSError: return False


def drives():
    out = []
    for d in tree():
        path = d["path"]; loop = PLAY and d["type"] == "loop"
        if not loop and (d["type"] not in ("disk", "rom") or not (d["hotplug"] or d["rm"]) or re.match(r"/dev/(zram|nbd|loop|fd)", path)) or not d["size"] or soldered(path): continue
        nodes = list(every(d))
        if any(m in HOLDS for n in nodes for m in n.get("mountpoints") or [] if m): continue
        vols = []
        for n in nodes:
            fs = n.get("fstype") or ""
            if not fs or fs in ("swap", "LVM2_member", "linux_raid_member") or fs == "crypto_LUKS" and n.get("children"): continue
            if fs != "crypto_LUKS" and any(n is not x and x in list(every(n)) for x in nodes) and n["type"] == "disk": continue
            vols.append({"path": n["path"], "name": n.get("label") or "", "fs": fs, "size": n["size"], "free": int(n["fsavail"]) if n.get("fsavail") else None,
                "at": next((m for m in n.get("mountpoints") or [] if m), ""), "locked": fs == "crypto_LUKS", "efi": "EFI" in (n.get("partlabel") or "") or n.get("label") in ("EFI", "ARCHISO_EFI")})
        if len(vols) > 1: vols = [v for v in vols if not v["efi"] or v["at"]] or vols
        kind = "disc" if d["type"] == "rom" else "card" if "mmcblk" in path or re.search(r"card|\bSD\b|reader", d.get("model") or "", re.I) else "usb"
        maker = " ".join(x for x in ((d.get("vendor") or "").strip(), (d.get("model") or "").strip()) if x and x != "ATA")
        out.append({"path": path, "kind": kind, "name": next((v["name"] for v in vols if v["name"]), "") or maker or {"disc": "Disc", "card": "Memory card", "usb": "USB drive"}[kind], "maker": maker, "size": d["size"], "vols": vols})
    return out


def users(at):
    """the programs that still have something open there"""
    names = set()
    for p in Path("/proc").iterdir():
        if not p.name.isdigit(): continue
        try:
            links = [p / "cwd", p / "exe", *(p / "fd").iterdir()]
            for l in links:
                try: to = os.readlink(l)
                except OSError: continue
                if to == at or to.startswith(at + "/"): names.add((p / "comm").read_text().strip()); break
        except OSError: pass
    return sorted(names)


def why(text):
    last = next((l for l in reversed(text.splitlines()) if l.strip()), "")
    return re.sub(r"^Error [\w ]+ /dev/\S+: |GDBus\.Error:[\w.]+: ", "", last).strip() or "That did not work"


def mount(dev):
    at = next((v["at"] for d in drives() for v in d["vols"] if v["path"] == dev and v["at"]), "")
    if at: return at
    code, out = run("udisksctl", "mount", "-b", dev)
    m = re.search(r" at (/.+?)\.?$", out, re.M)
    if code or not m:
        if "wrong fs type" in out or "unknown filesystem" in out: raise SystemExit(json.dumps({"error": "This computer can not read what is on it"}))
        raise SystemExit(json.dumps({"error": why(out)}))
    return m[1]


def show(at): subprocess.Popen(["xdg-open", at], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)


def eject(path):
    d = next((d for d in drives() if d["path"] == path), None)
    if not d: return {"error": "It is not there any more"}
    node = next(n for n in tree() if n["path"] == path)
    for n in every(node):
        for at in [m for m in n.get("mountpoints") or [] if m]:
            code, out = run("udisksctl", "unmount", "-b", n["path"])
            if code: who = users(at); return {"error": f"Still used by {', '.join(who)}. Close that first" if who else "Something still uses it. Close its files first" if "busy" in out else why(out)}
    for n in every(node):
        if n.get("fstype") == "crypto_LUKS" and n.get("children"):
            code, out = run("udisksctl", "lock", "-b", n["path"])
            if code: return {"error": why(out)}
    # nothing is written to it from here on. A stick is switched off too; a card reader would not come back, so that stays
    if d["kind"] == "disc": run("eject", path, t=30)
    elif d["kind"] == "usb" and node["type"] == "disk": run("udisksctl", "power-off", "-b", path)
    return {"done": True, "name": d["name"], "off": d["kind"] == "usb"}


def main(a):
    what = a[0] if a else "list"
    if what == "list": return drives()
    if len(a) < 2 or not any(a[1] in [d["path"], *(v["path"] for v in d["vols"])] for d in drives()): return {"error": "It is not there any more"}
    if what == "open": at = mount(a[1]); show(at); return {"done": True, "at": at}
    if what == "unlock":
        code, out = run("udisksctl", "unlock", "-b", a[1], "--key-file", "/dev/stdin", stdin=sys.stdin.readline().rstrip("\n"))
        m = re.search(r" as (/dev/\S+?)\.?$", out, re.M)
        if code or not m: return {"error": "That is not the password" if re.search(r"No key available|Operation not permitted|passphrase", out) else why(out)}
        at = mount(m[1]); show(at); return {"done": True, "at": at}
    if what == "eject": return eject(a[1])
    return {"error": __doc__}


if __name__ == "__main__": print(json.dumps(main(sys.argv[1:])))
